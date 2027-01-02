-- LeelUI / Sunip.lua
-- 르엘 선입 보드 (B안): 파티원마다 선입 1개 · 던전 → 우두머리 → 템 순서로 골라요
--   * 르엘 쓰는 파티원끼리 보드를 주고받아요 (애드온 메시지 · 채팅 없이)
--   * [파티에 알리기] = 파티 채팅으로 모두의 선입을 한 번에
--   * 선입 템이 주사위에 뜨면: 파티 채팅 한 줄 (르엘 쓰는 사람 중 한 명만) + 르엘 주사위 카드에 "○○ 선입 · 포기해요"
--   * 골드 없이 찜과 알림만 해요
--   * /선입 = 보드 열기

local ADDON, ns = ...
local L = function(s) return ns.L and ns.L(s) or s end
local C = ns.C
local MEDIA = ns.MEDIA or "Interface\\AddOns\\LeelUI\\media\\"
local PREFIX = "LeelSunip"
local PINK = { 0.95, 0.7, 0.76 }
local DIM = { 0.66, 0.57, 0.56 }
local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end

local function DB()
    ns.db.sunip = ns.db.sunip or {}
    local d = ns.db.sunip
    if d.on == nil then d.on = true end
    if d.chat == nil then d.chat = true end      -- 선입 템이 뜨면 파티 채팅
    if d.rec == nil then d.rec = true end        -- 르엘 주사위 카드에 누구 선입인지
    if d.btn == nil then d.btn = true end        -- 파티 창 옆 단추
    d.claims = d.claims or {}                    -- [이름] = { id = 템, d = 던전 열쇠 }
    return d
end

----------------------------------------------------------------------
-- 파티원
----------------------------------------------------------------------
local TEST = false        -- 시험 모드 (가짜 파티 · 채팅 대신 내 창에만)
local testClaims = {}
local function Claims() return TEST and testClaims or DB().claims end
local FAKE = { { "방패곰", "WARRIOR" }, { "빛의사제", "PRIEST" }, { "얼음토끼", "MAGE" }, { "매사냥", "HUNTER" } }

local function KeyOf(name)
    if type(name) ~= "string" or Secret(name) or name == "" then return nil end
    if Ambiguate then return Ambiguate(name, "none") end
    return (name:gsub("%-.*$", ""))
end
local function UnitKey(unit)
    local ok, n = pcall(GetUnitName, unit, true)
    if not ok then return nil end
    return KeyOf(n)
end
local function Me() return UnitKey("player") end
local function Members()
    local out = {}
    local function add(u)
        if UnitExists(u) then
            local k = UnitKey(u)
            if k then
                local _, file = UnitClass(u)
                out[#out + 1] = { key = k, unit = u, class = file, leader = UnitIsGroupLeader and UnitIsGroupLeader(u) }
            end
        end
    end
    add("player")
    if TEST then
        for i, f in ipairs(FAKE) do out[#out + 1] = { key = f[1], class = f[2], leader = i == 1, fake = true } end
        return out
    end
    if not IsInRaid() then for i = 1, 4 do add("party" .. i) end end
    return out
end
local function RealGroup() return IsInGroup() and not IsInRaid() end
local function InGroupNow() return TEST or RealGroup() end
local function Channel()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    return "PARTY"
end

----------------------------------------------------------------------
-- 템
----------------------------------------------------------------------
local function ItemIDOf(link)
    if type(link) ~= "string" or Secret(link) then return nil end
    return tonumber(link:match("item:(%d+)"))
end
-- 템 정보: 새 클라이언트(C_Item) 먼저 · 옛 이름은 있을 때만 · 오류가 나도 멈추지 않게
local function GII(id)
    if not id then return end
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not f then return end
    local ok, n, link, q = pcall(f, id)
    if ok then return n, link, q end
end
-- "도면 전부" 선입: 특정 도면이 아니라 어떤 도면이 떠도 그 사람 것 (템 번호 대신 ANY)
local ANY = -9
ns.SUNIP_ANY = ANY
local function IsRecipe(id)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not (f and id) or id == ANY then return false end
    local ok, _, _, sub, _, _, cls = pcall(f, id)
    return ok and cls == 9, ok and sub or nil
end
local function ItemName(id)
    if id == ANY then return L("도면 전부") end
    local n = GII(id)
    if not n and id and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return n
end
local function ItemLink(id)
    if id == ANY then return "[" .. L("도면 전부") .. "]" end
    local _, link = GII(id)
    if link then return link end
    ItemName(id)
    return "[" .. (L("템 ") .. tostring(id)) .. "]"
end
local function ItemIcon(id)
    if not id then return 134400 end
    if id == ANY then return "Interface\\Icons\\INV_Scroll_03" end
    if C_Item and C_Item.GetItemIconByID then
        local ok, ic = pcall(C_Item.GetItemIconByID, id); if ok and ic then return ic end
    end
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if f then local ok, _, _, _, _, ic = pcall(f, id); if ok and ic then return ic end end
    return 134400
end
local function ItemQColor(id)
    if id == ANY then return { 1, 0.85, 0.5 } end
    local _, _, q = GII(id)
    if not q and id and C_Item and C_Item.GetItemQualityByID then local ok, r = pcall(C_Item.GetItemQualityByID, id); if ok then q = r end end
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return { c.r, c.g, c.b } end
    return { 1, 1, 1 }
end
local function DungeonName(key)
    local LD = _G.LeelMapDungeonData
    if LD and key then for _, d in ipairs(LD.dungeons) do if d.key == key then return (ns.EnOn and ns.EnOn()) and d.en or d.ko end end end
    return key or "?"
end

-- 누가 이 템을 선입했나
local function OwnerOf(id)
    if not id then return nil end
    for k, c in pairs(Claims()) do if c.id == id then return k end end
    -- 도면이면: "도면 전부"를 건 사람
    for k, c in pairs(Claims()) do if c.id == ANY and IsRecipe(id) then return k end end
end
ns.SunipOwnerOf = OwnerOf

----------------------------------------------------------------------
-- 채팅 · 애드온 메시지 (전투 · 우두머리 중 막히면 잠깐 뒤에)
----------------------------------------------------------------------
local queue = {}
local function Locked()
    return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() or false
end
local function Flush()
    if #queue == 0 then return end
    if Locked() then C_Timer.After(2, Flush) return end
    local q = table.remove(queue, 1)
    if q.addon then
        if C_ChatInfo and C_ChatInfo.SendAddonMessage then pcall(C_ChatInfo.SendAddonMessage, PREFIX, q.text, q.ch) end
    else
        local f = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
        pcall(f, q.text, q.ch)
    end
    if #queue > 0 then C_Timer.After(0.25, Flush) end
end
local function Push(text, addon)
    if TEST then
        if not addon then print("|cffaaaaff[" .. L("파티") .. "] [" .. (Me() or "?") .. "]: " .. text .. "|r  |cff8a7a78(" .. L("시험 · 나만 보여요") .. ")|r") end
        return
    end
    if not RealGroup() then return end
    queue[#queue + 1] = { text = text, ch = Channel(), addon = addon }
    if #queue == 1 then C_Timer.After(0, Flush) end
end
local function Say(text) Push(text, false) end
local function Send(text) Push(text, true) end

----------------------------------------------------------------------
-- 보드 바꾸기 · 주고받기
----------------------------------------------------------------------
local users = {}      -- 르엘 쓰는 파티원 [이름] = true
local Refresh         -- 창 다시 그리기 (아래에서)

local function SetClaim(who, id, dkey, fromNet)
    if not who then return end
    local cl = Claims()
    if id then
        -- 한 템은 한 사람만
        for k, c in pairs(cl) do if k ~= who and c.id == id then cl[k] = nil end end
        cl[who] = { id = id, d = dkey }
    else
        cl[who] = nil
    end
    if not fromNet then Send("C\t" .. who .. "\t" .. (id or 0) .. "\t" .. (dkey or "")) end
    if Refresh then Refresh() end
end
local function SendBoard()
    local parts = {}
    for k, c in pairs(Claims()) do parts[#parts + 1] = k .. "=" .. c.id .. "=" .. (c.d or "") end
    Send("B\t" .. table.concat(parts, ","))
end
local function Prune()
    if not InGroupNow() then return end
    local here = {}
    for _, m in ipairs(Members()) do here[m.key] = true end
    for k in pairs(DB().claims) do if not here[k] then DB().claims[k] = nil end end
    for k in pairs(users) do if not here[k] then users[k] = nil end end
end
-- 템이 떨어질 때 채팅으로 말할 사람: 파티장 (르엘을 쓰면) → 르엘 쓰는 사람 중 이름 첫 번째
local function Announcer()
    local me = Me()
    users[me or "?"] = true
    for _, m in ipairs(Members()) do if m.leader and users[m.key] then return m.key end end
    local best
    for k in pairs(users) do if not best or k < best then best = k end end
    return best
end

local function OnAddon(msg, sender)
    local who = KeyOf(sender)
    if not who or who == Me() or type(msg) ~= "string" then return end
    users[who] = true
    local cmd, a, b, c = strsplit("\t", msg)
    if cmd == "H" then
        SendBoard()
    elseif cmd == "C" then
        local id = tonumber(b)
        SetClaim(a, (id and (id > 0 or id == ANY)) and id or nil, (c and c ~= "") and c or nil, true)
    elseif cmd == "B" then
        -- 받은 보드: 내가 모르는 사람 칸만 채워요 (내 칸은 내가 정해요)
        local cl = DB().claims
        for item in (a or ""):gmatch("[^,]+") do
            local k, id, d = strsplit("=", item)
            id = tonumber(id)
            if k and id and k ~= Me() and not cl[k] then
                local taken = false
                for _, x in pairs(cl) do if x.id == id then taken = true end end
                if not taken then cl[k] = { id = id, d = (d and d ~= "") and d or nil } end
            end
        end
        if Refresh then Refresh() end
    elseif cmd == "X" then
        wipe(DB().claims)
        if Refresh then Refresh() end
    end
end

-- 파티 채팅으로 모두의 선입
local function Announce()
    if not InGroupNow() then print("|cfff2b3c2[" .. L("르엘 선입") .. "]|r " .. L("파티에 있을 때 알릴 수 있어요")) return end
    local cl = Claims()
    local list = {}
    for _, m in ipairs(Members()) do if cl[m.key] then list[#list + 1] = { k = m.key, c = cl[m.key] } end end
    if #list == 0 then print("|cfff2b3c2[" .. L("르엘 선입") .. "]|r " .. L("아직 아무도 선입을 안 정했어요")) return end
    local dset, dkey = {}, nil
    for _, e in ipairs(list) do if e.c.d then dset[e.c.d] = true; dkey = e.c.d end end
    local n = 0; for _ in pairs(dset) do n = n + 1 end
    local head = "[" .. L("르엘 선입") .. "] " .. ((n == 1) and (DungeonName(dkey) .. " · ") or "")
    local cur = head
    for i, e in ipairs(list) do
        local part = e.k .. " " .. ItemLink(e.c.id) .. ((i < #list) and " · " or "")
        if #cur + #part > 250 and cur ~= head then Say(cur); cur = "[" .. L("르엘 선입") .. "] " end
        cur = cur .. part
    end
    local tail = " · " .. L("나머지 차비")
    if #cur + #tail <= 250 then cur = cur .. tail end
    Say(cur)
end
ns.SunipAnnounce = Announce

----------------------------------------------------------------------
-- 주사위에 선입 템이 뜨면
----------------------------------------------------------------------
-- 말하는 순서: 파티장 → 르엘 쓰는 사람 이름 순. 앞사람이 말하면 (채팅에 그 줄이 보이면) 나는 안 해요
--   앞사람이 꺼 뒀거나 못 말하면 다음 사람이 1.5초 뒤에 대신 말해요
local saidRoll, saidItem = {}, {}
local function Note(what)      -- 왜 말했나 · 안 했나 (최근 12개 · 문제 찾기용)
    local d = DB(); d.slog = d.slog or {}
    table.insert(d.slog, 1, date("%m/%d %H:%M:%S") .. " " .. what)
    while #d.slog > 12 do table.remove(d.slog) end
end
local function TurnNo()
    local me, first = Me(), Announcer()
    if first == me then return 0 end
    local l = {}
    for k in pairs(users) do if k ~= first then l[#l + 1] = k end end
    table.sort(l)
    for i, k in ipairs(l) do if k == me then return i end end
    return #l + 1
end
local function SayDrop(id, link, extra)
    local owner = OwnerOf(id)
    if not owner then return false end
    local d = DB()
    if not d.chat then Note("꺼짐 " .. id) return true end
    if saidItem[id] and GetTime() - saidItem[id] < 90 then return true end
    local turn = TurnNo()
    local asked = GetTime()
    C_Timer.After((extra or 0) + turn * 1.5, function()
        if saidItem[id] and saidItem[id] >= asked - 5 then Note("이미 말함 " .. id) return end
        if not OwnerOf(id) then return end
        saidItem[id] = GetTime()
        Note("말함 " .. id .. " 순서 " .. turn .. (Locked() and " · 게임이 채팅 잠금 → 풀리면" or ""))
        Say("[" .. L("르엘 선입") .. "] " .. link .. " " .. L("드랍") .. " → " .. OwnerOf(id) .. " " .. L("선입! 다른 분은 포기해 주세요"))
    end)
    return true
end
local function OnRoll(rollID, try)
    if not DB().on or saidRoll[rollID] then return end
    local ok, link = pcall(GetLootRollItemLink, rollID)
    local id = ok and ItemIDOf(link)
    if not id then      -- 막 떴을 땐 템 정보가 아직 비어 있을 때가 있어요 → 조금 뒤 다시
        try = (try or 0) + 1
        if try <= 8 then C_Timer.After(0.4, function() OnRoll(rollID, try) end) else Note("템을 못 읽음 " .. tostring(rollID)) end
        return
    end
    saidRoll[rollID] = true
    if not SayDrop(id, link) and next(Claims()) then Note("선입 아님 " .. id) end
end
-- 주사위 없이 줍는 파티 (자유 획득 · 담당자 획득): 내가 연 전리품 창에 선입 템이 있으면
local function OnLootOpen()
    if not DB().on or not RealGroup() or not next(Claims()) then return end
    local okN, n = pcall(GetNumLootItems)
    if not okN or type(n) ~= "number" or Secret(n) then return end
    for i = 1, n do
        local ok, link = pcall(GetLootSlotLink, i)
        local id = ok and ItemIDOf(link)
        if id and OwnerOf(id) then SayDrop(id, link, 1) end
    end
end
-- 누가 이미 말했는지 파티 채팅으로 확인
local function OnSaid(msg)
    if type(msg) ~= "string" or Secret(msg) or not msg:find("|Hitem:", 1, true) then return end
    if not (msg:find("르엘 선입", 1, true) or msg:find(L("르엘 선입"), 1, true)) or not msg:find("→", 1, true) then return end
    local id = tonumber(msg:match("|Hitem:(%d+)"))
    if id then saidItem[id] = GetTime() end
end
-- 시험: 선입한 템 하나가 떨어진 것처럼 (채팅 줄 + 르엘 주사위 카드)
local dropN = 0
local function TestDrop()
    local list = {}
    for k, c in pairs(Claims()) do list[#list + 1] = { k = k, c = c } end
    if #list == 0 then print("|cfff2b3c2[" .. L("르엘 선입") .. "]|r " .. L("먼저 아무 파티원에게 선입을 하나 넣어 보세요")) return end
    table.sort(list, function(a, b) return a.k < b.k end)
    dropN = (dropN % #list) + 1      -- 누를 때마다 다음 사람 선입
    local pick = list[dropN]
    local pid = pick.c.id == ANY and 8030 or pick.c.id      -- "도면 전부" 시험은 아무 도면 하나로
    local _, link = GII(pid)
    link = link or ("item:" .. pid)
    Say("[" .. L("르엘 선입") .. "] " .. ItemLink(pid) .. " " .. L("드랍") .. " → " .. pick.k .. " " .. L("선입! 다른 분은 포기해 주세요"))
    if ns.RollTestLink then ns.RollTestLink(link) end
end
-- 르엘 주사위 카드가 불러요: 누구 선입이면 추천을 바꿔요
function ns.SunipRollRec(link)
    local d = DB()
    if not (d.on and d.rec) then return nil end
    local owner = OwnerOf(ItemIDOf(link))
    if not owner then
        if ns.SunipRaidRec then return ns.SunipRaidRec(link) end
        return nil
    end
    if owner == Me() then return "need", PINK, L("내 선입이에요 · 입찰하세요") end
    return "pass", { 1, 0.6, 0.55 }, (L("%s 님 선입 · 포기해요")):format(owner)
end

----------------------------------------------------------------------
-- 창
----------------------------------------------------------------------
local F
local sel, stage, dkey, boss, scroll = nil, 1, nil, nil, 0
local W, H = 720, 400
local AW, AH = W - 28, H - 174   -- 칸 묶음 크기

local CELL, CELL_H, SELC = { 0.15, 0.11, 0.1 }, { 0.21, 0.16, 0.15 }, { 0.27, 0.15, 0.18 }
local function Plate(fr, r, fill, a)
    local f, e = ns.RoundPlate(fr, r, fill or { 1, 1, 1 }, { 1, 1, 1 })
    fr.fill, fr.edge = f, e
    function fr:Look(c, alpha, edge, ea)
        self.fill:SetColor(c, alpha)
        self.edge:SetColor(edge or c, ea or alpha)
    end
    fr:Look(CELL, 1, CELL, 1)
end

local function ClassIcon(t, file)
    if not file then t:SetTexture(134400) return end
    local ok = pcall(t.SetAtlas, t, "classicon-" .. file:lower())
    if not ok or not t:GetAtlas() then
        if CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[file] then
            t:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
            t:SetTexCoord(unpack(CLASS_ICON_TCOORDS[file]))
        end
    end
end

----------------------------------------------------------------------
-- 템 · 도면 검색
--   장비 = 르엘이 아는 던전 드랍 · 도면 = 게임 자료에서 "제조법" 종류를 훑어요 (어디서 나오는지는 자료가 없어요)
--   이름은 게임이 천천히 불러 줘서, 조금씩 받아 두고 받는 대로 결과를 늘려요
----------------------------------------------------------------------
local SR = { src = {}, pool = {}, name = {}, cho = {}, sub = {} }
local CHO = { "ㄱ", "ㄲ", "ㄴ", "ㄷ", "ㄸ", "ㄹ", "ㅁ", "ㅂ", "ㅃ", "ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅉ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ" }
-- 도면이 나오는 곳 (공개된 드랍 기록을 모은 사실 자료 · 2026-12): 야영 도면 26종은 이름으로, 나머지는 번호로 맞춰요
--   { 한국어 이름, 영어 이름, 던전, 우두머리 }
local BP = {
    { "발효조", "Fermenter", "ruinsoflordaeron", "라스마엘" }, { "모루", "Anvil", "deadmines", "길니드" },
    { "수리 로봇", "Repair Bot", "deadmines", "스니드" }, { "쿠키의 잔칫상", "Cookie's Feast", "deadmines", "쿠키" },
    { "수습 모닥불", "Journeyman Campfire", "wailingcaverns", "군주 서펜티스" }, { "현장 안내서", "Field Guide", "wailingcaverns", "여군주 아나콘드라" },
    { "무두질 선반", "Tanning Rack", "shadowfang", "도살자 칼날발톱" }, { "독소 연구대", "Toxin Study", "shadowfang", "사령관 스프링베일" },
    { "낚시 선반", "Fishing Rack", "blackfathom", "겔리하스트" }, { "바위 정원", "Rock Garden", "excavationsite", "유물 수호자" },
    { "온실", "Greenhouse", "excavationsite", "그늘이빨" }, { "물레", "Spinning Wheel", "dalaran", "불안정한 파수꾼" },
    { "비전 수거기", "Arcane Salvager", "dalaran", "대마법사의 망령" }, { "숙련 모닥불", "Expert Campfire", "kroldok", "노예파괴자 그록스" },
    { "낚시 오두막", "Fishing Hut", "sunkentemple", "예언자 잠말란" }, { "타오르는 주조소", "Molten Foundry", "blackrockdepths", "사자 화염채찍" },
    { "대가의 가열로", "Master Forge", "blackrockdepths", "골렘 군주 아젤마크" }, { "덫사냥꾼의 작업대", "Trapper's Workbench", "upperblackrock", "괴수" },
    { "철 가마", "Iron Oven", "lowerblackrock", "병참장교 지그리스" }, { "씨앗 교배기", "Seed Hybridizer", "diremaul_west", "굽이나무 텐드리스" },
    { "베틀", "Loom", "stratholme_ud", "남작부인 아나스타리" }, { "무정부주의자의 작업대", "Anarchist's Workbench", "stratholme", "에즈라 그림" },
    { "바느질 기계", "Sewing Machine", "scholomance", "벡투스" }, { "연금술 실험실", "Alchemy Laboratory", "scholomance", "라스 프로스트위스퍼" },
    { "역병 의사의 실험실", "Plague Doctor's Laboratory", "scholomance", "학자 테올렌 크라스티노브" }, { "비전 가열로", "Arcane Forge", "shapersterrace", "나나야" },
}
local RSRC = {
    [13520] = { "scholomance", "라스 프로스트위스퍼" }, [13519] = { "stratholme", "발나자르" }, [13518] = { "upperblackrock", "사령관 드라키사스" },
    [13521] = { "upperblackrock", "기스" }, [11813] = { "blackrockdepths", "불의군주 록코르" }, [11207] = { "blackrockdepths", "화염술사 로어그레인" },
    [11610] = { "blackrockdepths", "그리즐" }, [11612] = { "blackrockdepths", "리블리 스크류스피곳" },
}
local RANGES = { { 1, 25000 }, { 180000, 280000 } }
SR.ALIAS = { [13335] = "남작마 남작 말 탈것 리븐데어 죽음마 죽마", [20520] = "암룬 암흑룬 다크룬 마나룬" }
function SR.Key(t) return (t:lower():gsub("[%s%p]+", "")) end
function SR.Cho(t)
    local out, i, n = {}, 1, #t
    while i <= n do
        local c = t:byte(i)
        if c >= 0xE0 and c < 0xF0 and i + 2 <= n then
            local cp = (c - 0xE0) * 4096 + (t:byte(i + 1) - 0x80) * 64 + (t:byte(i + 2) - 0x80)
            out[#out + 1] = (cp >= 0xAC00 and cp <= 0xD7A3) and CHO[math.floor((cp - 0xAC00) / 588) + 1] or t:sub(i, i + 2)
            i = i + 3
        else out[#out + 1] = t:sub(i, i); i = i + 1 end
    end
    return table.concat(out)
end
function SR.Bad(n)
    for _, w in ipairs({ "TEST", "Test", "PH]", "OLD", "Old)", "Deprecated", "UNUSED", "Unused", "미사용", "사용하지 않", "사용 안", "테스트", "폐기" }) do if n:find(w, 1, true) then return true end end
end
function SR.Put(id, n)
    if SR.name[id] then return end
    if SR.src[id] == false or SR.sub[id] then
        SR.save[id] = n
        -- 어디서 나오는 도면인지
        local r = RSRC[id]
        if not r then
            local tail = SR.Key((n:gsub("^[^:]+:%s*", "")))
            r = SR.bp[tail]
        end
        if r then SR.src[id] = { { d = r[1], dn = DungeonName(r[1]), b = r[2] } } end
    end
    if SR.Bad(n) then SR.name[id] = ""; return end
    local k = SR.Key(n)
    if SR.ALIAS[id] then k = k .. SR.Key(L(SR.ALIAS[id])) end          -- 별명으로도 찾아요
    SR.name[id] = k; SR.cho[id] = SR.Cho(k); SR.fresh = true
end
function SR.Start()
    if SR.on then return end
    SR.on = true
    SR.bp = {}
    for _, e in ipairs(BP) do SR.bp[SR.Key(e[1])] = { e[3], e[4] }; SR.bp[SR.Key(e[2])] = { e[3], e[4] } end
    -- 도면 번호와 이름은 한 번 찾으면 기억해 둬요 (게임이 바뀌거나 언어가 바뀌면 다시)
    local d = DB()
    local ver = tostring((GetBuildInfo and select(2, GetBuildInfo())) or "") .. (GetLocale and GetLocale() or "")
    if type(d.rnames) ~= "table" or d.rnames.v ~= ver then d.rnames = { v = ver, ids = {}, n = {} } end
    SR.save = d.rnames.n
    local wait, left = {}, 0        -- 이름을 기다리는 번호들 (앞쪽부터)
    local function Add(id) if not SR.name[id] then wait[#wait + 1] = id end end
    local function AddRecipe(id)
        if SR.src[id] ~= nil then return end
        local _, sub = IsRecipe(id)
        SR.src[id] = false; SR.sub[id] = type(sub) == "string" and SR.Key(sub) or ""
        SR.pool[#SR.pool + 1] = id
        if SR.save[id] then SR.Put(id, SR.save[id]) else Add(id) end
    end
    local gear = {}
    for _, dg in ipairs(ns.BiSSunipDungeons and ns.BiSSunipDungeons() or {}) do
        for _, b in ipairs(ns.BiSSunipBosses and ns.BiSSunipBosses(dg.key) or {}) do
            for _, id in ipairs(b.items) do
                if not SR.src[id] then SR.src[id] = {}; SR.pool[#SR.pool + 1] = id; gear[#gear + 1] = id end
                table.insert(SR.src[id], { d = dg.key, dn = dg.name, b = b.name })
                if dg.key == dkey then Add(id) end       -- 지금 고른 던전 먼저
            end
        end
    end
    local known = d.rnames.done
    if known then for _, id in ipairs(d.rnames.ids) do AddRecipe(id) end end
    local ri, at = known and (#RANGES + 1) or 1, RANGES[1][1]
    local f, el, pos, round, gearIn = CreateFrame("Frame"), 0, 1, 0, false
    -- 이름이 도착하는 대로
    pcall(f.RegisterEvent, f, "GET_ITEM_INFO_RECEIVED"); pcall(f.RegisterEvent, f, "ITEM_DATA_LOAD_RESULT")
    f:SetScript("OnEvent", function(_, _, id)
        if type(id) == "number" and SR.src[id] ~= nil and not SR.name[id] then local n = GII(id); if n then SR.Put(id, n) end end
    end)
    f:SetScript("OnUpdate", function(self, dt)
        -- 도면 번호 훑기 (한 번만 · 나눠서)
        if ri <= #RANGES then
            local last = math.min(RANGES[ri][2], at + 1500)
            for id = at, last do if IsRecipe(id) then AddRecipe(id); d.rnames.ids[#d.rnames.ids + 1] = id end end
            at = last + 1
            if at > RANGES[ri][2] then ri = ri + 1; at = RANGES[ri] and RANGES[ri][1] or 0 end
            if ri > #RANGES then d.rnames.done = true end
        elseif not gearIn then
            gearIn = true; for _, id in ipairs(gear) do Add(id) end        -- 도면 다음에 나머지 장비
        end
        -- 이름 묻기: 한 바퀴 돌고, 아직 안 온 것만 모아 1초 뒤에 다시 (한꺼번에 물으면 서버가 흘려요)
        local n = 0
        while wait[pos] and n < 30 do
            local id = wait[pos]; pos = pos + 1
            if not SR.name[id] then n = n + 1; local nm = ItemName(id); if nm then SR.Put(id, nm) end end
        end
        el = el + dt
        if el > 1 then
            el = 0
            if SR.fresh and F and F:IsShown() and (SR.Active() or stage == 3) then SR.fresh = nil; Refresh() end
            if not wait[pos] and gearIn then
                local rest = {}
                for _, id in ipairs(wait) do if not SR.name[id] then rest[#rest + 1] = id end end
                round = (#rest < left or left == 0) and 0 or round + 1; left = #rest
                wait, pos = rest, 1
                if #rest == 0 or round >= 8 then      -- 8번 물어도 그대로면 게임에 없는 이름
                    SR.done = true; self:SetScript("OnUpdate", nil)
                    if F and F:IsShown() and (SR.Active() or stage == 3) then Refresh() end
                end
            end
        end
    end)
end
function SR.Text() return F and F.sb and SR.Key(F.sb:GetText() or "") or "" end
function SR.Active() return F and F.sb and (F.sb:HasFocus() or SR.Text() ~= "") and true or false end
-- 도면을 뜻하는 말 → 맨 앞에 "도면 전부"
function SR.WantAny(q)
    if q == "" then return true end
    for _, w in ipairs({ "도면전부", "도안", "조리법", "제조법", "주문식", "설계도", "recipe", "plans", "pattern", "formula", "schematic" }) do
        if w:find(q, 1, true) or q:find(w, 1, true) then return true end
    end
    return SR.Cho("도면전부"):find(q, 1, true) ~= nil
end
function SR.Find(q)
    local out = {}
    if q ~= "" then
        for _, id in ipairs(SR.pool) do
            local n = SR.name[id]
            if n and n ~= "" and (n:find(q, 1, true) or SR.cho[id]:find(q, 1, true) or (SR.sub[id] and SR.sub[id] ~= "" and SR.sub[id]:find(q, 1, true))) then
                local src, rank = SR.src[id], 3
                if src then rank = 2; for _, e in ipairs(src) do if e.d == dkey then rank = 1 end end end
                local at = n:find(q, 1, true)
                out[#out + 1] = { id = id, r = rank, h = at == 1 and 0 or 1, n = n }
            end
        end
        table.sort(out, function(a, b)
            if a.r ~= b.r then return a.r < b.r end
            if a.h ~= b.h then return a.h < b.h end
            if a.n ~= b.n then return a.n < b.n end
            return a.id < b.id
        end)
    end
    local list = {}
    if SR.WantAny(q) then list[1] = ANY end
    for _, e in ipairs(out) do list[#list + 1] = e.id end
    return list
end
-- 어디서 나오나 (지금 고른 던전 먼저)
function SR.Where(id)
    if id == ANY then return L("어떤 도면이 떠도 이 사람 것"), dkey end
    local src = SR.src[id]
    if not src then return IsRecipe(id) and L("도면 · 나오는 곳 모름") or L("나오는 곳 모름"), nil end
    local e = src[1]
    for _, x in ipairs(src) do if x.d == dkey then e = x break end end
    return e.b .. " · " .. e.dn, e.d
end
function SR.Pick(id)
    if not (sel and id) then return end
    local cl = Claims()
    local owner
    for k, c in pairs(cl) do if c.id == id then owner = k end end
    if owner == sel then SetClaim(sel, nil) return end
    if owner then
        print("|cfff2b3c2[" .. L("르엘 선입") .. "]|r " .. (L("이미 %s 님 선입이에요 · 그 칸을 오른쪽 클릭하면 비워요")):format(owner))
        return
    end
    local _, d = SR.Where(id)
    SetClaim(sel, id, d)
    print("|cfff2b3c2[" .. L("르엘 선입") .. "]|r " .. (L("%s 님 선입: %s")):format(sel, ItemLink(id)))
end
-- 검색칸에 커서가 있을 때 템을 Shift + 클릭 → 바로 선입
function SR.Link(link)
    if not (F and F:IsVisible() and F.sb and F.sb:HasFocus() and sel) then return end
    local id = ItemIDOf(link)
    if not id or (SR.last == id and GetTime() - (SR.lastT or 0) < 0.3) then return end   -- 두 길로 같이 와도 한 번만
    SR.last, SR.lastT = id, GetTime()
    if not (Claims()[sel] and Claims()[sel].id == id) then SR.Pick(id) end
end
if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", SR.Link) end
if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", SR.Link) end

local function WowPaint()
    -- 르엘 던전 창이 와우 모양이면 분홍 → 금색 (창을 처음 만들 때 한 번)
    if ns.WowOn and ns.WowOn() and not PINK.wow then
        PINK[1], PINK[2], PINK[3] = 1, 0.82, 0; PINK.wow = true
        DIM[1], DIM[2], DIM[3] = 0.72, 0.66, 0.55
    end
end
local function Build()
    WowPaint()
    F = CreateFrame("Frame", "LeelUI_Sunip", UIParent)
    F:SetSize(W, H); F:SetPoint("CENTER", 0, 60)
    F:SetFrameStrata("DIALOG"); F:SetToplevel(true); F:SetClampedToScreen(true)
    F:EnableMouse(true); F:SetMovable(true); F:RegisterForDrag("LeftButton")
    F:SetScript("OnDragStart", F.StartMoving); F:SetScript("OnDragStop", F.StopMovingOrSizing)
    local sh = F:CreateTexture(nil, "BACKGROUND", nil, -8); sh:SetTexture(MEDIA .. "tile_glow"); sh:SetPoint("TOPLEFT", -20, 20); sh:SetPoint("BOTTOMRIGHT", 20, -20); sh:SetVertexColor(0, 0, 0, 0.8)
    ns.RoundPlate(F, 16, { 0.1, 0.07, 0.06, 0.98 }, { PINK[1], PINK[2], PINK[3], 0.55 })
    -- 머리
    local ic = F:CreateTexture(nil, "ARTWORK"); ic:SetTexture(MEDIA .. "hb_loot"); ic:SetSize(18, 18); ic:SetPoint("TOPLEFT", 16, -15); ic:SetVertexColor(PINK[1], PINK[2], PINK[3])
    local t = ns.Font(F, 15, { 1, 1, 1 }); t:SetPoint("LEFT", ic, "RIGHT", 7, 0); t:SetText(L("선입 보드"))
    local chip = CreateFrame("Frame", nil, F); chip:SetSize(58, 18); chip:SetPoint("LEFT", t, "RIGHT", 8, 0)
    local cb = ns.RoundRect(chip, 9, { 1, 1, 1 }, "BACKGROUND", 0, 0); cb:SetColor({ 1, 1, 1 }, 0.07)
    local ct = ns.Font(chip, 10.5, DIM); ct:SetPoint("CENTER"); ct:SetText(L("1명 1개"))
    local x = CreateFrame("Button", nil, F); x:SetSize(22, 22); x:SetPoint("TOPRIGHT", -10, -10)
    x.t = ns.Font(x, 16, { 0.56, 0.5, 0.48 }); x.t:SetPoint("CENTER"); x.t:SetText("×"); x:SetScript("OnClick", function() F:Hide() end)
    x:SetScript("OnEnter", function(self) self.t:SetTextColor(1, 1, 1) end); x:SetScript("OnLeave", function(self) self.t:SetTextColor(0.56, 0.5, 0.48) end)
    -- A안: 중요한 단추 하나만 채우고 (둥근 8) · 나머지는 테두리 없는 글씨 단추
    F.say = CreateFrame("Button", nil, F); F.say:SetHeight(28); F.say:SetPoint("RIGHT", x, "LEFT", -8, 0)
    F.say.bg = ns.RoundRect(F.say, 8, PINK, "BACKGROUND", 0, 0)
    F.say.t = ns.Font(F.say, 12.5, { 0.16, 0.08, 0.1 }); F.say.t:SetPoint("CENTER"); F.say.t:SetShadowColor(0, 0, 0, 0); F.say.t:SetText(L("파티에 알리기"))
    F.say:SetWidth((F.say.t:GetStringWidth() or 70) + 28)
    F.say:SetScript("OnClick", function() Announce() end)
    F.say:SetScript("OnEnter", function(self) self.bg:SetColor({ 1, 0.8, 0.85 }, 1) end)
    F.say:SetScript("OnLeave", function(self) self.bg:SetColor(PINK, 1) end)
    local function TextBtn(label, fn)
        local b = CreateFrame("Button", nil, F); b:SetHeight(28)
        b.t = ns.Font(b, 12.5, { 0.8, 0.72, 0.69 }); b.t:SetPoint("CENTER"); b.t:SetText(label)
        b:SetWidth((b.t:GetStringWidth() or 50) + 16)
        b.ul = b:CreateTexture(nil, "ARTWORK"); b.ul:SetTexture(ns.WHITE); b.ul:SetHeight(1)
        b.ul:SetPoint("TOPLEFT", b.t, "BOTTOMLEFT", 0, -2); b.ul:SetPoint("TOPRIGHT", b.t, "BOTTOMRIGHT", 0, -2); b.ul:SetVertexColor(1, 1, 1, 0.7); b.ul:Hide()
        b:SetScript("OnEnter", function(self) self.t:SetTextColor(1, 1, 1); self.ul:Show() end)
        b:SetScript("OnLeave", function(self) self.t:SetTextColor(0.8, 0.72, 0.69); self.ul:Hide() end)
        b:SetScript("OnClick", fn)
        return b
    end
    F.clr = TextBtn(L("비우기"), function() wipe(Claims()); Send("X"); Refresh() end)
    F.clr:SetPoint("RIGHT", F.say, "LEFT", -6, 0)
    -- 시험 모드: 가짜 파티원 4명 · [시험 드랍] = 선입 템이 떨어진 것처럼 (채팅은 내 창에만)
    F.drop = TextBtn(L("시험 드랍"), function() TestDrop() end)
    F.drop:SetPoint("RIGHT", F.clr, "LEFT", -2, 0)
    F.testChip = CreateFrame("Frame", nil, F); F.testChip:SetSize(64, 18); F.testChip:SetPoint("LEFT", chip, "RIGHT", 6, 0)
    local tb = ns.RoundRect(F.testChip, 9, { 1, 0.81, 0.44 }, "BACKGROUND", 0, 0); tb:SetColor({ 1, 0.81, 0.44 }, 0.2)
    local tt = ns.Font(F.testChip, 10.5, { 1, 0.85, 0.55 }); tt:SetPoint("CENTER"); tt:SetText(L("시험 중"))
    F:HookScript("OnHide", function()
        if TEST then TEST = false; wipe(testClaims); sel = nil; print("|cfff2b3c2[" .. L("르엘 선입") .. "]|r " .. L("시험을 끝냈어요")) end
    end)
    -- 파티원 5칸
    F.mem = {}
    local mw = (W - 28 - 4 * 6) / 5
    for i = 1, 5 do
        local b = CreateFrame("Button", nil, F); b:SetSize(mw, 42); b:SetPoint("TOPLEFT", 14 + (i - 1) * (mw + 6), -48)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        Plate(b, 11)
        b.cls = b:CreateTexture(nil, "ARTWORK"); b.cls:SetSize(26, 26); b.cls:SetPoint("LEFT", 8, 0)
        local m = b:CreateMaskTexture(); m:SetTexture(MEDIA .. "circle", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); m:SetAllPoints(b.cls); b.cls:AddMaskTexture(m)
        b.name = ns.Font(b, 12); b.name:SetPoint("LEFT", b.cls, "RIGHT", 6, 0); b.name:SetWidth(mw - 76); b.name:SetJustifyH("LEFT"); b.name:SetWordWrap(false)
        b.slot = CreateFrame("Frame", nil, b); b.slot:SetSize(28, 28); b.slot:SetPoint("RIGHT", -8, 0)
        b.slotBg = ns.RoundRect(b.slot, 7, PINK, "ARTWORK", 0, 0)
        b.slotIn = ns.RoundRect(b.slot, 6, { 0.1, 0.07, 0.06 }, "ARTWORK", 1, 1.5)
        b.plus = ns.Font(b.slot, 15, PINK); b.plus:SetPoint("CENTER"); b.plus:SetText("+")
        b.item = b.slot:CreateTexture(nil, "OVERLAY"); b.item:SetPoint("TOPLEFT", 1.5, -1.5); b.item:SetPoint("BOTTOMRIGHT", -1.5, 1.5); b.item:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b:SetScript("OnClick", function(self, btn)
            if not self.m then return end
            if btn == "RightButton" then SetClaim(self.m.key, nil); return end
            sel = self.m.key
            if stage < 1 then stage = 1 end
            Refresh()
        end)
        b:SetScript("OnEnter", function(self)
            if not self.m then return end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(self.m.key, 1, 1, 1)
            local c = Claims()[self.m.key]
            if c then
                GameTooltip:AddLine(DungeonName(c.d) .. " · " .. (ItemName(c.id) or "…"), PINK[1], PINK[2], PINK[3])
                GameTooltip:AddLine(L("오른쪽 클릭 = 선입 비우기"), DIM[1], DIM[2], DIM[3])
            else
                GameTooltip:AddLine(L("누르면 선입 고르기"), DIM[1], DIM[2], DIM[3])
            end
            if users[self.m.key] or self.m.key == Me() then GameTooltip:AddLine(L("르엘 사용 중 · 보드를 함께 봐요"), 0.6, 0.9, 0.6) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        F.mem[i] = b
    end
    -- 안내 · 단계
    F.who = ns.Font(F, 12.5, PINK); F.who:SetPoint("TOPLEFT", 16, -104)
    F.empty = ns.Font(F, 13, DIM); F.empty:SetPoint("CENTER", 0, -50)
    -- 단계 = 밑줄 탭 (A안): 지금 = 흰 글씨 + 분홍 밑줄 · 지난 단계 = 누르면 돌아가요
    F.tabLine = F:CreateTexture(nil, "ARTWORK"); F.tabLine:SetTexture(ns.WHITE); F.tabLine:SetHeight(1)
    F.tabLine:SetPoint("TOPLEFT", 16, -150); F.tabLine:SetPoint("TOPRIGHT", -16, -150); F.tabLine:SetVertexColor(1, 1, 1, 0.08)
    -- 던전 정렬 (던전 단계에서만): 낮은 레벨 · 높은 레벨 · 내 레벨 · 이름 · 글씨 단추 + 밑줄
    F.sorts = {}
    local SORTS = { { "lo", L("낮은 레벨") }, { "hi", L("높은 레벨") }, { "me", L("내 레벨") }, { "name", L("이름") } }
    local prev
    for i = #SORTS, 1, -1 do
        local d = SORTS[i]
        local b = CreateFrame("Button", nil, F); b:SetHeight(22)
        b.t = ns.Font(b, 11.5, { 0.6, 0.53, 0.51 }); b.t:SetPoint("CENTER"); b.t:SetText(d[2])
        b:SetWidth((b.t:GetStringWidth() or 40) + 12)
        b.ul = b:CreateTexture(nil, "OVERLAY"); b.ul:SetTexture(ns.WHITE); b.ul:SetHeight(1.5)
        b.ul:SetPoint("TOPLEFT", b.t, "BOTTOMLEFT", 0, -3); b.ul:SetPoint("TOPRIGHT", b.t, "BOTTOMRIGHT", 0, -3); b.ul:SetVertexColor(PINK[1], PINK[2], PINK[3], 1)
        if prev then b:SetPoint("RIGHT", prev, "LEFT", -2, 0) else b:SetPoint("TOPRIGHT", F, "TOPRIGHT", -14, -98) end   -- 아랫줄 오른쪽은 검색칸
        b.key = d[1]
        b:SetScript("OnClick", function() DB().sort = d[1]; scroll = 0; Refresh() end)
        b:SetScript("OnEnter", function(self) self.t:SetTextColor(1, 1, 1) end)
        b:SetScript("OnLeave", function() Refresh() end)
        F.sorts[i] = b
        prev = b
    end
    F.sortLab = ns.Font(F, 11, { 0.45, 0.39, 0.37 }); F.sortLab:SetPoint("RIGHT", prev, "LEFT", -4, 0); F.sortLab:SetText(L("정렬"))
    -- 템 · 도면 검색 (단계 줄 오른쪽): 쓰면 모든 던전에서 · 템을 Shift + 클릭하면 바로 선입
    local sb = CreateFrame("EditBox", nil, F); F.sb = sb
    sb:SetSize(236, 24); sb:SetPoint("TOPRIGHT", F, "TOPRIGHT", -14, -122)
    Plate(sb, 7); sb:Look({ 0.04, 0.03, 0.03 }, 1, PINK, 0.35)
    sb:SetAutoFocus(false); sb:SetFont(ns.FONT, 12.5, ""); sb:SetTextColor(1, 0.97, 0.92); sb:SetTextInsets(26, 22, 0, 0); sb:SetMaxLetters(40)
    sb.ic = sb:CreateTexture(nil, "OVERLAY"); sb.ic:SetSize(12, 12); sb.ic:SetPoint("LEFT", 8, 0)
    if not pcall(sb.ic.SetAtlas, sb.ic, "common-search-magnifyingglass") then sb.ic:SetTexture("Interface\\Common\\UI-Searchbox-Icon") end
    sb.ic:SetVertexColor(PINK[1], PINK[2], PINK[3])
    sb.ph = ns.Font(sb, 11.5, { 0.55, 0.48, 0.46 }); sb.ph:SetPoint("LEFT", 26, 0); sb.ph:SetText(L("템 · 도면 찾기 (초성도 돼요)"))
    sb.x = CreateFrame("Button", nil, sb); sb.x:SetSize(20, 20); sb.x:SetPoint("RIGHT", -2, 0)
    sb.x.t = ns.Font(sb.x, 14, DIM); sb.x.t:SetPoint("CENTER"); sb.x.t:SetText("×"); sb.x:Hide()
    sb.x:SetScript("OnClick", function() sb:SetText(""); sb:ClearFocus(); Refresh() end)
    sb:SetScript("OnTextChanged", function(self)
        local tx = self:GetText() or ""
        self.ph:SetShown(tx == ""); self.x:SetShown(tx ~= "")
        scroll = 0
        Refresh()
    end)
    sb:SetScript("OnEditFocusGained", function(self) self:Look({ 0.04, 0.03, 0.03 }, 1, PINK, 1); SR.Start(); scroll = 0; Refresh() end)
    sb:SetScript("OnEditFocusLost", function(self) self:Look({ 0.04, 0.03, 0.03 }, 1, PINK, 0.35); Refresh() end)
    sb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    F.cnt = ns.Font(F, 10.5, DIM); F.cnt:SetPoint("BOTTOMLEFT", 18, 4)
    F:HookScript("OnHide", function() sb:SetText(""); sb:ClearFocus() end)
    F.steps = {}
    for i = 1, 3 do
        local s = CreateFrame("Button", nil, F); s:SetHeight(24)
        s.t = ns.Font(s, 13); s.t:SetPoint("LEFT", 0, 0)
        s.v = ns.Font(s, 12, { 0.62, 0.55, 0.53 }); s.v:SetPoint("LEFT", s.t, "RIGHT", 4, 0); s.v:SetWordWrap(false)
        s.ul = s:CreateTexture(nil, "OVERLAY"); s.ul:SetTexture(ns.WHITE); s.ul:SetHeight(2)
        s.ul:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", 0, -2); s.ul:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", 0, -2); s.ul:SetVertexColor(PINK[1], PINK[2], PINK[3], 1)
        s:SetScript("OnClick", function()
            local was = SR.Active()
            if was then F.sb:SetText(""); F.sb:ClearFocus() end      -- 검색 중이면 검색부터 닫아요
            if i < stage or was then stage = math.min(stage, i); scroll = 0; Refresh() end
        end)
        s:SetScript("OnEnter", function(self) if i < stage then self.t:SetTextColor(1, 1, 1) end end)
        s:SetScript("OnLeave", function() Refresh() end)
        F.steps[i] = s
    end
    -- 칸 묶음 (던전 · 우두머리 · 템이 같이 써요)
    F.area = CreateFrame("Frame", nil, F)
    F.area:SetPoint("TOPLEFT", 14, -160); F.area:SetPoint("BOTTOMRIGHT", -14, 14)
    F.area:EnableMouseWheel(true)
    F.area:SetScript("OnMouseWheel", function(_, d) scroll = math.max(0, scroll - d); Refresh() end)
    F.cells = {}
    F.more = ns.Font(F, 10.5, DIM); F.more:SetPoint("BOTTOMRIGHT", -18, 4)
    tinsert(UISpecialFrames, "LeelUI_Sunip")
    F:SetScript("OnShow", function() if InGroupNow() then Send("H") end end)
end

local function Cell(i)
    local c = F.cells[i]
    if c then return c end
    c = CreateFrame("Button", nil, F.area)
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    Plate(c, 10)
    -- 던전 그림 (르엘 BiS 와 같은 그림) · 칸 모양으로 둥글게 · 왼쪽은 글씨가 보이게 흐리게
    c.art = c:CreateTexture(nil, "BORDER")
    c.art:SetPoint("TOPLEFT", 1, -1); c.art:SetPoint("BOTTOMRIGHT", -1, 1)
    c.artMask = c:CreateMaskTexture()
    c.artMask:SetTexture(MEDIA .. "sp_cellmask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    c.artMask:SetAllPoints(c.art); c.art:AddMaskTexture(c.artMask)
    c.art:Hide()
    c.shade = c:CreateTexture(nil, "BORDER", nil, 1); c.shade:SetTexture(ns.WHITE)
    c.shade:SetPoint("TOPLEFT", c.art, "TOPLEFT"); c.shade:SetPoint("BOTTOMRIGHT", c.art, "BOTTOMRIGHT")
    c.shade:AddMaskTexture(c.artMask); c.shade:Hide()
    c.ic = c:CreateTexture(nil, "ARTWORK"); c.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.nb = CreateFrame("Frame", nil, c); c.nb:SetSize(26, 26); c.nb:SetPoint("LEFT", 8, 0)
    ns.RoundRect(c.nb, 13, { 0.23, 0.14, 0.16 }, "ARTWORK", 0, 0)
    c.num = ns.Font(c.nb, 13, PINK); c.num:SetPoint("CENTER")
    c.nb:Hide()
    c.t = ns.Font(c, 12.5); c.t:SetJustifyH("LEFT"); c.t:SetWordWrap(false)
    c.s = ns.Font(c, 10.5, DIM); c.s:SetJustifyH("LEFT"); c.s:SetWordWrap(false)
    c.r = ns.Font(c, 11, DIM); c.r:SetJustifyH("RIGHT")
    c.ic:Hide()
    -- 즐겨찾기 별 (던전 칸만)
    c.star = CreateFrame("Button", nil, c); c.star:SetSize(22, 22); c.star:SetPoint("TOPRIGHT", -3, -3); c.star:SetFrameLevel(c:GetFrameLevel() + 3)
    c.star.t = ns.Font(c.star, 15, { 1, 0.82, 0.35 }); c.star.t:SetPoint("CENTER")
    c.star:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.on and L("즐겨찾기 빼기") or L("즐겨찾기 · 맨 위로"), 1, 1, 1); GameTooltip:Show() end)
    c.star:SetScript("OnLeave", function() GameTooltip:Hide() end)
    c.star:Hide()
    c:SetScript("OnEnter", function(self)
        self:Look(self.on and SELC or CELL_H, 1, self.on and PINK or CELL_H, 1)
        if self.itemID then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(self.itemID); GameTooltip:Show() end
    end)
    c:SetScript("OnLeave", function(self) self:Look(self.col or CELL, 1, self.edgeC or CELL, 1); GameTooltip:Hide() end)
    F.cells[i] = c
    return c
end
local function ResetCell(c)
    c:Hide(); c.itemID = nil; c.col, c.alpha, c.edgeC, c.edgeA = nil, nil, nil, nil
    c.ic:Hide(); c.nb:Hide(); c.art:Hide(); c.shade:Hide(); c.star:Hide()
    c.t:SetText(""); c.s:SetText(""); c.r:SetText(""); c:SetAlpha(1); c.s:SetWidth(0)
    c.t:ClearAllPoints(); c.s:ClearAllPoints(); c.r:ClearAllPoints(); c.ic:ClearAllPoints()
end
local function Paint(c, on, dim)
    c.on = on
    if on then c.col, c.alpha, c.edgeC, c.edgeA = SELC, 1, PINK, 1
    else c.col, c.alpha, c.edgeC, c.edgeA = CELL, 1, CELL, 1 end
    c:Look(c.col, c.alpha, c.edgeC, c.edgeA)
    c:SetAlpha(dim and 0.42 or 1)
end

function Refresh()
    if not (F and F:IsShown()) then return end
    F.drop:SetShown(TEST); F.testChip:SetShown(TEST)
    local cl = Claims()
    local mem = Members()
    if sel then local ok = false; for _, m in ipairs(mem) do if m.key == sel then ok = true end end; if not ok then sel = nil end end
    -- 파티원
    for i = 1, 5 do
        local b, m = F.mem[i], mem[i]
        b.m = m
        if m then
            b:Show()
            ClassIcon(b.cls, m.class)
            local cc = m.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
            b.name:SetText(m.key)
            if cc then b.name:SetTextColor(cc.r, cc.g, cc.b) else b.name:SetTextColor(1, 1, 1) end
            local c = cl[m.key]
            if c then
                b.item:SetTexture(ItemIcon(c.id)); b.item:Show(); b.plus:Hide()
                local qc = ItemQColor(c.id); b.slotBg:SetColor(qc, 1)
            else
                b.item:Hide(); b.plus:Show(); b.slotBg:SetColor(PINK, 0.45)
            end
            if m.key == sel then b:Look(SELC, 1, PINK, 1) else b:Look(CELL, 1, CELL, 1) end
        else
            b:Hide()
        end
    end
    for _, c in ipairs(F.cells) do ResetCell(c) end
    F.more:SetText(""); F.cnt:SetText("")
    F.sb:SetShown(sel ~= nil)
    if not sel then
        F.who:SetText(""); F.tabLine:Hide(); for _, s in ipairs(F.steps) do s:Hide() end
        for _, b in ipairs(F.sorts) do b:Hide() end; F.sortLab:Hide()
        F.empty:SetText(InGroupNow() and L("선입을 정할 파티원을 눌러 주세요") or L("파티에 들어가면 파티원이 여기에 떠요 · 지금은 내 선입만 정할 수 있어요"))
        F.empty:Show()
        if not InGroupNow() and mem[1] then sel = mem[1].key; F.empty:Hide(); return Refresh() end
        return
    end
    F.empty:Hide()
    F.who:SetText((L("%s 님 선입 고르기")):format(sel))
    -- 단계 탭 (A안)
    local names = { L("던전"), L("우두머리"), L("템") }
    local vals = { (stage > 1 and dkey) and DungeonName(dkey) or "", (stage > 2 and boss) and boss.name or "", "" }
    local x = 16
    F.tabLine:Show()
    local sortKey = DB().sort or "lo"
    for _, b in ipairs(F.sorts) do
        b:SetShown(stage == 1 and not SR.Active())
        local on = b.key == sortKey
        b.t:SetTextColor(on and 1 or 0.6, on and 1 or 0.53, on and 1 or 0.51); b.ul:SetShown(on)
    end
    F.sortLab:SetShown(stage == 1 and not SR.Active())
    for i, s in ipairs(F.steps) do
        s.t:SetText(names[i]); s.v:SetText(vals[i] ~= "" and ("· " .. vals[i]) or "")
        local w = (s.t:GetStringWidth() or 30) + ((vals[i] ~= "") and ((s.v:GetStringWidth() or 0) + 4) or 0)
        s:SetWidth(w)
        s:ClearAllPoints(); s:SetPoint("TOPLEFT", F, "TOPLEFT", x, -124)
        local now, done = i == stage, i < stage
        local tc = now and { 1, 1, 1 } or (done and { 0.8, 0.72, 0.69 } or { 0.45, 0.39, 0.37 })
        s.t:SetTextColor(tc[1], tc[2], tc[3])
        s.ul:SetShown(now)
        s:Show()
        x = x + w + 30
    end
    local aw = AW
    if SR.Active() then SR.Paint(aw) return end
    if stage == 1 then
        local list = ns.BiSSunipDungeons and ns.BiSSunipDungeons() or {}
        local here = _G.LeelMap_CurrentDungeonKey and _G.LeelMap_CurrentDungeonKey()
        -- 정렬 (기본 = 낮은 레벨)
        local sk = DB().sort or "lo"
        local plv = UnitLevel("player") or 60
        local function Far(d) if plv < d.lo then return d.lo - plv elseif plv > d.hi then return plv - d.hi end return 0 end
        table.sort(list, function(a, b)
            if sk == "hi" then
                if a.hi ~= b.hi then return a.hi > b.hi end
                if a.lo ~= b.lo then return a.lo > b.lo end
            elseif sk == "me" then
                local fa, fb = Far(a), Far(b)
                if fa ~= fb then return fa < fb end
                if a.lo ~= b.lo then return a.lo > b.lo end
            elseif sk == "name" then
                return tostring(a.name) < tostring(b.name)
            else
                if a.lo ~= b.lo then return a.lo < b.lo end
                if a.hi ~= b.hi then return a.hi < b.hi end
            end
            return tostring(a.name) < tostring(b.name)
        end)
        -- 순서: 지금 있는 던전 → 즐겨찾기 (레벨 순 그대로) → 나머지
        local fav = DB().fav or {}
        DB().fav = fav
        local top, mid, rest = {}, {}, {}
        for _, d in ipairs(list) do
            if d.key == here then top[#top + 1] = d elseif fav[d.key] then mid[#mid + 1] = d else rest[#rest + 1] = d end
        end
        list = {}
        for _, g in ipairs({ top, mid, rest }) do for _, d in ipairs(g) do list[#list + 1] = d end end
        local cols, ch = 4, 44
        local cw = (aw - (cols - 1) * 6) / cols
        local rows = math.floor(AH / (ch + 6))
        local maxSkip = math.max(0, math.ceil(#list / cols) - rows)
        scroll = math.min(scroll, maxSkip)
        local n = 0
        for i = scroll * cols + 1, #list do
            if n >= rows * cols then break end
            local d = list[i]
            n = n + 1
            local c = Cell(n)
            c:SetSize(cw, ch); c:ClearAllPoints(); c:SetPoint("TOPLEFT", ((n - 1) % cols) * (cw + 6), -math.floor((n - 1) / cols) * (ch + 6))
            c.t:SetPoint("TOPLEFT", 12, -8); c.t:SetWidth(cw - 40); c.t:SetText(d.name); c.t:SetTextColor(1, 1, 1)
            local isFav = fav[d.key] and true or false
            c.star.on = isFav
            c.star.t:SetText(isFav and "★" or "☆"); c.star.t:SetTextColor(isFav and 1 or 0.75, isFav and 0.82 or 0.68, isFav and 0.35 or 0.66)
            c.star:SetAlpha(isFav and 1 or 0.7)
            c.star:SetScript("OnClick", function() fav[d.key] = (not isFav) or nil; scroll = 0; Refresh() end)
            c.star:Show()
            c.s:SetPoint("TOPLEFT", c.t, "BOTTOMLEFT", 0, -2); c.s:SetText(((d.key == here) and ("|cfff2b3c2" .. L("지금 여기") .. "|r · ") or "") .. (L("%d~%d레벨")):format(d.lo, d.hi))
            Paint(c, d.key == dkey or (not dkey and d.key == here))
            local art, own, aspect = nil, nil, nil
            if ns.BiSDungeonArt then art, own, aspect = ns.BiSDungeonArt(d.key) end
            if art then
                c.art:SetTexture(art)
                -- 칸 가로:세로에 맞게 그림 가운데를 잘라요 (로딩 그림은 살짝 위)
                local want = (cw - 2) / (ch - 2)
                local frac = math.min(1, (aspect or 4 / 3) / want)
                local top = own and (1 - frac) / 2 or math.max(0, 0.46 - frac / 2)
                c.art:SetTexCoord(0, 1, top, top + frac)
                c.art:SetVertexColor(1, 1, 1, 1)
                c.art:SetAlpha(c.on and 0.6 or 0.42); c.art:Show()   -- B안: 살짝 투명
                -- 왼쪽 글씨 쪽은 어둡게 → 오른쪽으로 갈수록 그림이 또렷
                c.shade:SetVertexColor(1, 1, 1, 1)
                local g0, g1 = CreateColor and CreateColor(0.08, 0.055, 0.05, 0.92), CreateColor and CreateColor(0.08, 0.055, 0.05, 0.15)
                if g0 and not pcall(c.shade.SetGradient, c.shade, "HORIZONTAL", g0, g1) then c.shade:SetColorTexture(0.08, 0.055, 0.05, 0.6) end
                c.shade:Show()
            end
            c:SetScript("OnClick", function() dkey = d.key; stage = 2; scroll = 0; Refresh() end)
            c:Show()
        end
        if maxSkip > 0 then F.more:SetText(L("휠 = 더 보기")) end
    elseif stage == 2 then
        local list = ns.BiSSunipBosses and ns.BiSSunipBosses(dkey) or {}
        local cols, ch = 4, 52
        local cw = (aw - (cols - 1) * 6) / cols
        local rows = math.floor(AH / (ch + 6))
        local maxSkip = math.max(0, math.ceil(#list / cols) - rows)
        scroll = math.min(scroll, maxSkip)
        local n = 0
        for i = scroll * cols + 1, #list do
            if n >= rows * cols then break end
            local b = list[i]
            n = n + 1
            local c = Cell(n)
            c:SetSize(cw, ch); c:ClearAllPoints(); c:SetPoint("TOPLEFT", ((n - 1) % cols) * (cw + 6), -math.floor((n - 1) / cols) * (ch + 6))
            c.nb:Show(); c.num:SetText(b.num and tostring(b.num) or "·")
            c.t:SetPoint("TOPLEFT", 40, -10); c.t:SetWidth(cw - 48); c.t:SetText(b.name); c.t:SetTextColor(1, 1, 1)
            local mine = 0
            for _, id in ipairs(b.items) do if OwnerOf(id) then mine = mine + 1 end end
            c.s:SetPoint("TOPLEFT", c.t, "BOTTOMLEFT", 0, -3)
            c.s:SetText((L("템 %d개")):format(#b.items) .. (mine > 0 and (" · |cfff2b3c2" .. (L("선입 %d")):format(mine) .. "|r") or ""))
            Paint(c, boss and boss.st == b.st)
            c:SetScript("OnClick", function() boss = b; stage = 3; scroll = 0; Refresh() end)
            c:Show()
        end
        if #list == 0 then F.empty:SetText(L("이 던전엔 아는 드랍이 없어요")); F.empty:Show() end
        if maxSkip > 0 then F.more:SetText(L("휠 = 더 보기")) end
    elseif stage == 3 and boss then
        SR.Start()      -- 이 우두머리가 주는 도면도 끝에 붙여요
        local list = {}
        for _, id in ipairs(boss.items) do list[#list + 1] = id end
        for _, id in ipairs(SR.pool) do
            local r = SR.sub[id] and SR.src[id]
            if r and r[1].d == dkey and r[1].b == boss.name then list[#list + 1] = id end
        end
        local cols, ch = 2, 38
        local cw = (aw - 6) / cols
        local rows = math.floor(AH / (ch + 6))
        local maxSkip = math.max(0, math.ceil(#list / cols) - rows)
        scroll = math.min(scroll, maxSkip)
        local n = 0
        for i = scroll * cols + 1, #list do
            if n >= rows * cols then break end
            local id = list[i]
            n = n + 1
            local c = Cell(n)
            c:SetSize(cw, ch); c:ClearAllPoints(); c:SetPoint("TOPLEFT", ((n - 1) % cols) * (cw + 6), -math.floor((n - 1) / cols) * (ch + 6))
            c.ic:SetSize(26, 26); c.ic:SetPoint("LEFT", 8, 0); c.ic:SetTexture(ItemIcon(id)); c.ic:Show()
            local qc = ItemQColor(id)
            c.t:SetPoint("LEFT", c.ic, "RIGHT", 8, 0); c.t:SetWidth(cw - 150); c.t:SetText(ItemName(id) or "…"); c.t:SetTextColor(qc[1], qc[2], qc[3])
            local owner = OwnerOf(id)
            c.r:SetPoint("RIGHT", -12, 0)
            if owner == sel then c.r:SetText("|cfff2b3c2● " .. owner .. "|r")
            elseif owner then c.r:SetText((L("%s 선입")):format(owner)) else c.r:SetText("○") end
            c.itemID = id
            Paint(c, owner == sel, owner and owner ~= sel)
            c:SetScript("OnClick", function(_, btn)
                if btn == "RightButton" or owner == sel then SetClaim(sel, nil)
                elseif owner then
                    print("|cfff2b3c2[" .. L("르엘 선입") .. "]|r " .. (L("이미 %s 님 선입이에요 · 그 칸을 오른쪽 클릭하면 비워요")):format(owner))
                    return
                else
                    SetClaim(sel, id, dkey)
                    print("|cfff2b3c2[" .. L("르엘 선입") .. "]|r " .. (L("%s 님 선입: %s")):format(sel, ItemLink(id)))
                end
            end)
            c:Show()
        end
        if maxSkip > 0 then F.more:SetText(L("휠 = 더 보기")) end
    end
end

-- 검색 결과 칸 (4줄 칸 · 그림 · 이름 · 우두머리와 던전 · 누구 선입)
function SR.Paint(aw)
    local q = SR.Text()
    local list = SR.Find(q)
    local cols, ch = 4, 52
    local cw = (aw - (cols - 1) * 6) / cols
    local rows = math.floor(AH / (ch + 6))
    local maxSkip = math.max(0, math.ceil(#list / cols) - rows)
    scroll = math.min(scroll, maxSkip)
    local cl, own = Claims(), {}
    for k, c in pairs(cl) do own[c.id] = k end
    local n = 0
    for i = scroll * cols + 1, #list do
        if n >= rows * cols then break end
        local id = list[i]
        n = n + 1
        local c = Cell(n)
        c:SetSize(cw, ch); c:ClearAllPoints(); c:SetPoint("TOPLEFT", ((n - 1) % cols) * (cw + 6), -math.floor((n - 1) / cols) * (ch + 6))
        c.ic:SetSize(32, 32); c.ic:SetPoint("LEFT", 8, 0); c.ic:SetTexture(ItemIcon(id)); c.ic:Show()
        local qc = ItemQColor(id)
        c.t:SetPoint("TOPLEFT", 47, -10); c.t:SetWidth(cw - 54); c.t:SetText(ItemName(id) or "…"); c.t:SetTextColor(qc[1], qc[2], qc[3])
        local owner = own[id]
        c.s:SetPoint("TOPLEFT", c.t, "BOTTOMLEFT", 0, -4); c.s:SetWidth(cw - 54)
        c.s:SetText(owner and ("|cfff2b3c2" .. (L("%s 선입")):format(owner) .. "|r") or (SR.Where(id)))
        if id ~= ANY then c.itemID = id end
        Paint(c, owner == sel, owner and owner ~= sel)
        c:SetScript("OnClick", function() SR.Pick(id) end)
        c:Show()
    end
    local found = #list - (list[1] == ANY and 1 or 0)
    if q == "" then F.cnt:SetText(L("템 이름을 쓰거나, 템을 Shift + 클릭하면 바로 선입돼요"))
    elseif not SR.done then F.cnt:SetText((L("%d개 찾음 · 이름을 불러오는 중")):format(found))
    else F.cnt:SetText((L("%d개 찾음 · 누르면 바로 선입")):format(found)) end
    if maxSkip > 0 then F.more:SetText(L("휠 = 더 보기")) end
end

function ns.SunipTest()
    if not F then Build() end
    TEST = true; wipe(testClaims); sel = nil
    print("|cfff2b3c2[" .. L("르엘 선입") .. "]|r " .. L("시험 시작 · 가짜 파티원 4명 · 선입을 넣고 [시험 드랍]을 눌러 보세요 · 창을 닫으면 끝"))
    if F:IsShown() then F:Hide(); TEST = true; wipe(testClaims) end
    stage, boss, scroll = 1, nil, 0
    dkey = _G.LeelMap_CurrentDungeonKey and _G.LeelMap_CurrentDungeonKey() or dkey
    if dkey then stage = 2 end
    F:Show()
    Refresh()
end
function ns.SunipToggle()
    if not F then Build() end
    if F:IsShown() then F:Hide() return end
    stage, boss, scroll = 1, nil, 0
    dkey = _G.LeelMap_CurrentDungeonKey and _G.LeelMap_CurrentDungeonKey() or dkey
    if dkey then stage = 2 end   -- 던전 안이면 우두머리부터
    F:Show()
    Refresh()
end

----------------------------------------------------------------------
-- 작은 보드 미리 보기 (주사위 토끼 단추의 선입 단추에 마우스) · D안
----------------------------------------------------------------------
local peek
local function BuildPeek()
    peek = CreateFrame("Frame", "LeelUI_SunipPeek", UIParent)
    peek:SetSize(270, 100); peek:SetFrameStrata("TOOLTIP"); peek:SetClampedToScreen(true); peek:EnableMouse(true)
    local sh = peek:CreateTexture(nil, "BACKGROUND", nil, -8); sh:SetTexture(MEDIA .. "tile_glow"); sh:SetPoint("TOPLEFT", -14, 14); sh:SetPoint("BOTTOMRIGHT", 14, -14); sh:SetVertexColor(0, 0, 0, 0.7)
    ns.RoundPlate(peek, 14, { 0.1, 0.07, 0.06, 0.97 }, { 0.95, 0.7, 0.76, 0.5 })
    peek.title = ns.Font(peek, 13, { 1, 1, 1 }); peek.title:SetPoint("TOPLEFT", 12, -10); peek.title:SetJustifyH("LEFT"); peek.title:SetWidth(200); peek.title:SetWordWrap(false)
    peek.cnt = ns.Font(peek, 11, DIM); peek.cnt:SetPoint("TOPRIGHT", -12, -11)
    peek.rows = {}
    for i = 1, 5 do
        local r = CreateFrame("Frame", nil, peek); r:SetSize(246, 22); r:SetPoint("TOPLEFT", 12, -32 - (i - 1) * 24)
        r.n = ns.Font(r, 11.5); r.n:SetPoint("LEFT"); r.n:SetWidth(70); r.n:SetJustifyH("LEFT"); r.n:SetWordWrap(false)
        r.ic = r:CreateTexture(nil, "ARTWORK"); r.ic:SetSize(18, 18); r.ic:SetPoint("LEFT", 74, 0); r.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.t = ns.Font(r, 11.5); r.t:SetPoint("LEFT", r.ic, "RIGHT", 6, 0); r.t:SetWidth(148); r.t:SetJustifyH("LEFT"); r.t:SetWordWrap(false)
        peek.rows[i] = r
    end
    peek.say = CreateFrame("Button", nil, peek); peek.say:SetSize(150, 26)
    peek.say.bg = ns.RoundRect(peek.say, 8, PINK, "BACKGROUND", 0, 0)
    peek.say.t = ns.Font(peek.say, 12, { 0.16, 0.08, 0.1 }); peek.say.t:SetShadowColor(0, 0, 0, 0); peek.say.t:SetPoint("CENTER"); peek.say.t:SetText(L("파티에 알리기"))
    peek.say:SetScript("OnClick", function() Announce() end)
    peek.say:SetScript("OnEnter", function(self) self.bg:SetColor({ 1, 0.8, 0.85 }, 1) end)
    peek.say:SetScript("OnLeave", function(self) self.bg:SetColor(PINK, 1) end)
    peek.open = CreateFrame("Button", nil, peek); peek.open:SetSize(84, 26)
    peek.open.t = ns.Font(peek.open, 12, { 0.8, 0.72, 0.69 }); peek.open.t:SetPoint("CENTER"); peek.open.t:SetText(L("보드 열기"))
    peek.open:SetScript("OnClick", function() peek:Hide(); if ns.RollFan then ns.RollFan(false) end; ns.SunipToggle() end)
    peek.open:SetScript("OnEnter", function(self) self.t:SetTextColor(1, 1, 1) end)
    peek.open:SetScript("OnLeave", function(self) self.t:SetTextColor(0.8, 0.72, 0.69) end)
    -- 단추 · 판 둘 다에서 마우스가 0.4초 떠나 있으면 닫기
    peek:SetScript("OnUpdate", function(self, el)
        local o = self.owner
        if not (o and o:IsVisible()) then self:Hide() return end
        if self:IsMouseOver(4, -4, -4, 4) or o:IsMouseOver() then self.away = 0
        else self.away = (self.away or 0) + el; if self.away > 0.4 then self:Hide() end end
    end)
end
function ns.SunipPeekOver() return peek and peek:IsShown() and peek:IsMouseOver() end
function ns.SunipPeek(owner)
    if not peek then BuildPeek() end
    local cl = Claims()
    local mem = Members()
    local dset, dk, n = {}, nil, 0
    for _, m in ipairs(mem) do local c = cl[m.key]; if c then n = n + 1; if c.d then dset[c.d] = true; dk = c.d end end end
    local nd = 0; for _ in pairs(dset) do nd = nd + 1 end
    if nd ~= 1 then dk = _G.LeelMap_CurrentDungeonKey and _G.LeelMap_CurrentDungeonKey() or dk end
    peek.title:SetText(L("선입") .. (dk and (" · " .. DungeonName(dk)) or ""))
    peek.cnt:SetText(n .. " / " .. #mem)
    for i, r in ipairs(peek.rows) do
        local m = mem[i]
        if m then
            r:Show()
            local cc = m.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
            r.n:SetText(m.key); if cc then r.n:SetTextColor(cc.r, cc.g, cc.b) else r.n:SetTextColor(1, 1, 1) end
            local c = cl[m.key]
            if c then
                r.ic:SetTexture(ItemIcon(c.id)); r.ic:Show()
                local qc = ItemQColor(c.id); r.t:SetText(ItemName(c.id) or "…"); r.t:SetTextColor(qc[1], qc[2], qc[3])
                r.t:ClearAllPoints(); r.t:SetPoint("LEFT", r.ic, "RIGHT", 6, 0)
            else
                r.ic:Hide(); r.t:SetText(L("아직")); r.t:SetTextColor(0.42, 0.36, 0.34)
                r.t:ClearAllPoints(); r.t:SetPoint("LEFT", r, "LEFT", 74, 0)
            end
        else
            r:Hide()
        end
    end
    local rows = math.max(1, #mem)
    local h = 32 + rows * 24 + 40
    peek:SetHeight(h)
    peek.say:ClearAllPoints(); peek.say:SetPoint("BOTTOMLEFT", 12, 10)
    peek.open:ClearAllPoints(); peek.open:SetPoint("LEFT", peek.say, "RIGHT", 8, 0)
    if not InGroupNow() then peek.say:SetAlpha(0.45) else peek.say:SetAlpha(1) end
    -- 단추 옆 (화면 가운데 쪽으로)
    peek:ClearAllPoints()
    local x = owner:GetCenter()
    local sc = (owner:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    if x and x * sc > (UIParent:GetWidth() or 0) / 2 then peek:SetPoint("RIGHT", owner, "LEFT", -10, 0)
    else peek:SetPoint("LEFT", owner, "RIGHT", 10, 0) end
    peek.owner = owner; peek.away = 0
    peek:Show()
end

----------------------------------------------------------------------
-- 파티 창 옆 단추
----------------------------------------------------------------------
local pbtn
local function PartyButton()
    local d = DB()
    local host = _G.LeelUI_Party
    local want = false   -- 파티 창 옆 단추는 뺐어요 (주사위 토끼 단추의 선입 단추로 · 2026-12)
    if not want then if pbtn then pbtn:Hide() end return end
    if not pbtn then
        pbtn = CreateFrame("Button", "LeelUI_SunipBtn", UIParent)
        pbtn:SetSize(26, 26); pbtn:SetFrameStrata("MEDIUM")
        ns.RoundPlate(pbtn, 9, { 0.1, 0.07, 0.06, 0.92 }, { 0.95, 0.7, 0.76, 0.6 })
        pbtn.ic = pbtn:CreateTexture(nil, "ARTWORK"); pbtn.ic:SetTexture(MEDIA .. "hb_loot"); pbtn.ic:SetSize(16, 16); pbtn.ic:SetPoint("CENTER"); pbtn.ic:SetVertexColor(PINK[1], PINK[2], PINK[3])
        pbtn:SetScript("OnClick", ns.SunipToggle)
        pbtn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(L("선입 보드"), PINK[1], PINK[2], PINK[3])
            GameTooltip:AddLine(L("파티원마다 선입 1개 · 던전 → 우두머리 → 템"), 1, 1, 1); GameTooltip:AddLine("/선입", DIM[1], DIM[2], DIM[3]); GameTooltip:Show()
        end)
        pbtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    pbtn:ClearAllPoints()
    pcall(pbtn.SetPoint, pbtn, "TOPLEFT", host, "TOPRIGHT", 6, 0)
    pbtn:Show()
end
ns.SunipButtonUpdate = PartyButton

----------------------------------------------------------------------
-- 이벤트
----------------------------------------------------------------------
local wasIn = false
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterEvent("GROUP_LEFT")
ev:RegisterEvent("CHAT_MSG_ADDON")
ev:RegisterEvent("START_LOOT_ROLL")
for _, e in ipairs({ "LOOT_OPENED", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER" }) do pcall(ev.RegisterEvent, ev, e) end
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
local infoT = 0
ev:SetScript("OnEvent", function(_, e, a1, a2, a3, a4)
    if e == "PLAYER_LOGIN" then
        DB()
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
        wasIn = InGroupNow()
        if not wasIn then wipe(DB().claims) end
        if wasIn then C_Timer.After(3, function() Send("H") end) end
        C_Timer.After(1, PartyButton)
    elseif e == "GROUP_ROSTER_UPDATE" then
        local now = InGroupNow()
        if now and not wasIn then wipe(DB().claims); wipe(users); Send("H") end
        if not now and wasIn then wipe(DB().claims); wipe(users) end
        wasIn = now
        Prune()
        PartyButton()
        if Refresh then Refresh() end
    elseif e == "GROUP_LEFT" then
        wipe(DB().claims); wipe(users); wasIn = false
        PartyButton()
        if Refresh then Refresh() end
    elseif e == "CHAT_MSG_ADDON" then
        if a1 == PREFIX then OnAddon(a2, a4) end
    elseif e == "START_LOOT_ROLL" then
        OnRoll(a1)
    elseif e == "LOOT_OPENED" then
        OnLootOpen()
    elseif e == "CHAT_MSG_PARTY" or e == "CHAT_MSG_PARTY_LEADER" or e == "CHAT_MSG_INSTANCE_CHAT" or e == "CHAT_MSG_INSTANCE_CHAT_LEADER" then
        OnSaid(a1)
    elseif e == "GET_ITEM_INFO_RECEIVED" then
        if F and F:IsShown() and GetTime() - infoT > 0.3 then infoT = GetTime(); C_Timer.After(0.3, Refresh) end
    elseif e == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(1, PartyButton)
    end
end)

----------------------------------------------------------------------
-- 공대 선입 목록 (2026-12): 공대장 · 부공대장이 공대 경보 / 공대 채팅에 「차비/고서/청령갑/…」 처럼 쓰면 받아 둬요
--   * 줄임말 ↔ 템: 템 이름에 줄임말 글자가 순서대로 있으면 「공대 선입일 수도 있어요」 · 주사위 카드에서 눌러 맞추면 기억 (다음 공대부터 바로)
--   * 「선입 외 몰차비」 같은 말도 받아서 목록에 없는 템은 「몰차비」
--   * 공대에서 나가면 목록은 지워요 (맞춘 짝은 남아요)
----------------------------------------------------------------------
local RD
local function RDB()
    local d = DB()
    d.rmap = d.rmap or {}       -- [줄임말] = 템 번호 (맞춘 짝 · 계속 남아요)
    d.rno = d.rno or {}         -- ["줄임말:템"] = true (아니에요)
    return d
end
local function Norm(t) return (t:gsub("%s+", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
-- 이름 글자 하나하나 (한글은 3바이트)
local function Chars(t) local o = {}; for ch in t:gmatch("[%z\1-\127\194-\244][\128-\191]*") do o[#o + 1] = ch end; return o end
local function InOrder(abbr, name)
    local a, n = Chars(Norm(abbr)), Chars(Norm(name))
    if #a == 0 then return false end
    local j = 1
    for i = 1, #n do if n[i] == a[j] then j = j + 1; if j > #a then return true end end end
    return false
end
local function IsOfficer(who)
    who = KeyOf(who); if not who then return false end
    for i = 1, (GetNumGroupMembers() or 0) do
        local ok, name, rank = pcall(GetRaidRosterInfo, i)
        if ok and name and KeyOf(name) == who then return (rank or 0) >= 1 end
    end
    return false
end
local function ParseList(msg)
    -- 템 링크는 바로 템으로 · 나머지는 「/」 로 나눈 줄임말
    local out = {}
    local plain = msg:gsub("|c[^|]*|H(item:[^|]+)|h%[([^%]]+)%]|h|r", function(h, nm)
        local id = tonumber(h:match("item:(%d+)")); out[#out + 1] = { abbr = nm, id = id }; return "/"
    end)
    for tok in plain:gmatch("[^/,]+") do
        local t = Norm(tok):gsub("^%[", ""):gsub("%]$", "")
        local n = #Chars(t)
        if n >= 1 and n <= 10 and not t:find("선입") then out[#out + 1] = { abbr = t } end
    end
    return out
end
local function RestOf(msg)
    if not msg:find("선입") then return nil end
    for _, w in ipairs({ "몰차비", "주사위", "주사", "입찰", "차비" }) do
        local a = msg:find("선입%s*외") and msg:find(w)
        if a then return w end
    end
end
local toastF
local function Toast(n, who, rest)
    if not toastF then
        toastF = CreateFrame("Button", nil, UIParent); toastF.leelKeep = true
        toastF:SetSize(320, 56); toastF:SetPoint("TOP", 0, -130); toastF:SetFrameStrata("HIGH"); toastF:Hide()
        if ns.RoundPlate then ns.RoundPlate(toastF, 16, { 0.09, 0.07, 0.06 }, { 0.95, 0.62, 0.72 }) end
        toastF.t = ns.Font(toastF, 14, PINK); toastF.t:SetPoint("TOP", 0, -10)
        toastF.s = ns.Font(toastF, 10.5, DIM); toastF.s:SetPoint("TOP", toastF.t, "BOTTOM", 0, -4)
        toastF:SetScript("OnClick", function(self) self:Hide(); if ns.SunipRaidShow then ns.SunipRaidShow() end end)
        toastF:SetScript("OnUpdate", function(self) if GetTime() > (self.till or 0) then self:Hide() end end)
    end
    toastF.t:SetText((L("공대 선입 목록을 받았어요 · %d개")):format(n))
    toastF.s:SetText((who or "?") .. (rest and (" · " .. L("선입 외") .. " = |cffffd36b" .. rest .. "|r") or "") .. " · " .. L("눌러서 보기"))
    toastF.till = GetTime() + 8; toastF:Show()
end
local function OnRaidChat(msg, sender, warn)
    if not (IsInRaid and IsInRaid()) or type(msg) ~= "string" or Secret(msg) or type(sender) ~= "string" or Secret(sender) then return end
    if not warn and not IsOfficer(sender) then return end
    local d = RDB()
    local rest = RestOf(msg)
    local list = ParseList(msg)
    local slashes = select(2, msg:gsub("/", ""))
    if #list >= 3 and (slashes >= 2 or msg:find("|Hitem:")) then
        d.raidList = { by = KeyOf(sender), t = time(), items = list, rest = (d.raidList and d.raidList.rest) or rest }
        if rest then d.raidList.rest = rest end
        for _, e in ipairs(list) do if e.id then d.rmap[e.abbr] = e.id end end
        Toast(#list, KeyOf(sender), d.raidList.rest)
        if RD and RD:IsShown() then RD:Paint() end
    elseif rest and d.raidList and KeyOf(sender) == d.raidList.by then
        d.raidList.rest = rest
        if RD and RD:IsShown() then RD:Paint() end
    end
end
-- 주사위 카드: 이 템이 공대 선입인지 (확인됨 / 짐작 / 몰차비)
local lastGuess = {}
function ns.SunipRaidRec(link)
    local d = RDB()
    local L0 = d.raidList
    if not (L0 and IsInRaid and IsInRaid()) then return nil end
    local id = ItemIDOf(link); if not id then return nil end
    local name = ItemName(id)
    for _, e in ipairs(L0.items) do
        if e.id == id or d.rmap[e.abbr] == id then lastGuess[link] = nil; return "pass", PINK, (L("공대 선입 · %s · 포기해요")):format(e.abbr) end
    end
    if name then
        for _, e in ipairs(L0.items) do
            if not d.rmap[e.abbr] and not d.rno[e.abbr .. ":" .. id] and InOrder(e.abbr, name) then
                lastGuess[link] = { abbr = e.abbr, id = id }
                return "pass", { 1, 0.83, 0.42 }, (L("공대 선입일 수도 있어요 · %s · 누르면 맞아요")):format(e.abbr)
            end
        end
    end
    if L0.rest then return "greed", { 1, 0.83, 0.42 }, (L("%s · 선입 목록에 없어요")):format(L0.rest) end
    return nil
end
-- 카드의 「…수도 있어요」 줄을 누르면: 왼쪽 = 맞아요 · 오른쪽 = 아니에요
function ns.SunipRaidConfirm(link, yes)
    local g = link and lastGuess[link]; if not g then return false end
    local d = RDB()
    if yes then d.rmap[g.abbr] = g.id else d.rno[g.abbr .. ":" .. g.id] = true end
    lastGuess[link] = nil
    if RD and RD:IsShown() then RD:Paint() end
    return true
end
function ns.SunipRaidGuessOf(link) return link and lastGuess[link] end

-- 공대 선입 창 (줄임말 칩)
local function BuildRD()
    RD = CreateFrame("Frame", "LeelUI_SunipRaid", UIParent)
    RD:SetSize(460, 150); RD:SetPoint("CENTER", 0, 120); RD:SetFrameStrata("DIALOG")
    RD:EnableMouse(true); RD:SetMovable(true); RD:RegisterForDrag("LeftButton")
    RD:SetScript("OnDragStart", RD.StartMoving); RD:SetScript("OnDragStop", RD.StopMovingOrSizing)
    if ns.RoundPlate then ns.RoundPlate(RD, 14, { 0.09, 0.075, 0.065 }, { 0.3, 0.24, 0.21 }) end
    tinsert(UISpecialFrames, "LeelUI_SunipRaid")
    RD.title = ns.Font(RD, 14, PINK); RD.title:SetPoint("TOPLEFT", 14, -12); RD.title:SetText(L("공대 선입"))
    RD.meta = ns.Font(RD, 10, DIM); RD.meta:SetPoint("TOPRIGHT", -36, -14)
    local x = CreateFrame("Button", nil, RD); x:SetSize(20, 20); x:SetPoint("TOPRIGHT", -10, -9)
    x.t = ns.Font(x, 14, DIM); x.t:SetPoint("CENTER"); x.t:SetText("×"); x:SetScript("OnClick", function() RD:Hide() end)
    RD.rest = ns.Font(RD, 11, { 1, 0.83, 0.42 })
    RD.hint = ns.Font(RD, 9.5, DIM)
    RD.chips = {}
    function RD:Paint()
        local d = RDB(); local L0 = d.raidList
        for _, c in ipairs(self.chips) do c:Hide() end
        if not L0 then
            self.meta:SetText(""); self.rest:SetText(L("아직 받은 목록이 없어요 · 공대장이 「/」 로 나눈 목록을 쓰면 받아요"))
            self.rest:ClearAllPoints(); self.rest:SetPoint("TOPLEFT", 14, -44); self.hint:SetText(""); self:SetHeight(80); return
        end
        self.meta:SetText((L0.by or "?") .. " · " .. date("%H:%M", L0.t) .. " · " .. #L0.items .. L("개"))
        local cx, cy, W2 = 14, -40, 432
        for i, e in ipairs(L0.items) do
            local c = self.chips[i]
            if not c then
                c = CreateFrame("Button", nil, self); c:SetHeight(24)
                if ns.RoundPlate then c.fill, c.edge = ns.RoundPlate(c, 12, { 0.17, 0.13, 0.12 }, { 0.17, 0.13, 0.12 }) end
                c.ic = c:CreateTexture(nil, "ARTWORK"); c.ic:SetSize(18, 18); c.ic:SetPoint("LEFT", 4, 0)
                c.a = ns.Font(c, 11.5, { 1, 0.95, 0.96 }); c.n = ns.Font(c, 10.5, DIM)
                c:RegisterForClicks("RightButtonUp")
                c:SetScript("OnClick", function(self2) local dd = RDB(); if self2.abbr then dd.rmap[self2.abbr] = nil; RD:Paint() end end)
                c:SetScript("OnEnter", function(self2)
                    GameTooltip:SetOwner(self2, "ANCHOR_TOP")
                    if self2.id then GameTooltip:SetItemByID(self2.id) else GameTooltip:AddLine(self2.abbr or "", 1, 1, 1); GameTooltip:AddLine(L("아직 템을 몰라요 · 주사위에 뜨면 카드에서 맞춰요"), 0.8, 0.8, 0.8, true) end
                    GameTooltip:AddLine(L("오른쪽 클릭 = 맞춘 짝 지우기"), 0.6, 0.6, 0.6)
                    GameTooltip:Show()
                end)
                c:SetScript("OnLeave", function() GameTooltip:Hide() end)
                self.chips[i] = c
            end
            local id = e.id or d.rmap[e.abbr]
            c.abbr, c.id = e.abbr, id
            c.a:SetText(e.abbr)
            c.ic:SetShown(id and true or false); if id then c.ic:SetTexture(ItemIcon(id)) end
            c.a:ClearAllPoints(); c.a:SetPoint("LEFT", id and 26 or 10, 0)
            local nm = id and ItemName(id)
            if nm then local q = ItemQColor(id); c.n:SetText(nm); c.n:SetTextColor(q[1], q[2], q[3]) else c.n:SetText("") end
            c.n:ClearAllPoints(); c.n:SetPoint("LEFT", c.a, "RIGHT", 6, 0)
            local w = (id and 26 or 10) + c.a:GetStringWidth() + (nm and (6 + c.n:GetStringWidth()) or 0) + 10
            c:SetWidth(w)
            if c.fill then
                if id then c.fill:SetColor({ 0.17, 0.13, 0.12 }, 1); c.edge:SetColor({ 0.17, 0.13, 0.12 }, 1)
                else c.fill:SetColor({ 0.09, 0.075, 0.065 }, 1); c.edge:SetColor({ 0.45, 0.42, 0.4 }, 1) end
            end
            if cx + w > W2 then cx = 14; cy = cy - 28 end
            c:ClearAllPoints(); c:SetPoint("TOPLEFT", cx, cy); c:Show()
            cx = cx + w + 6
        end
        cy = cy - 34
        self.rest:ClearAllPoints(); self.rest:SetPoint("TOPLEFT", 14, cy)
        self.rest:SetText(L0.rest and ((L("선입 외") .. " = " .. L0.rest .. " · " .. L("목록에 없는 템은 주사위 카드에 「%s」")):format(L0.rest)) or "")
        cy = cy - (L0.rest and 20 or 0)
        self.hint:ClearAllPoints(); self.hint:SetPoint("TOPLEFT", 14, cy)
        self.hint:SetText(L("점선 칩 = 아직 템을 몰라요 · 주사위 카드의 「…수도 있어요」 를 누르면 맞춰요 (오른쪽 클릭 = 아니에요)"))
        self:SetHeight(-cy + 26)
    end
end
function ns.SunipRaidShow()
    if not RD then BuildRD() end
    RD:Paint(); RD:Show()
end
local rev = CreateFrame("Frame")
for _, e in ipairs({ "CHAT_MSG_RAID_WARNING", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "GROUP_ROSTER_UPDATE", "GET_ITEM_INFO_RECEIVED" }) do pcall(rev.RegisterEvent, rev, e) end
rev:SetScript("OnEvent", function(_, e, msg, sender)
    if e == "GROUP_ROSTER_UPDATE" then
        if not (IsInRaid and IsInRaid()) and ns.db and ns.db.sunip then ns.db.sunip.raidList = nil end
        return
    end
    if e == "GET_ITEM_INFO_RECEIVED" then if RD and RD:IsShown() then RD:Paint() end return end
    pcall(OnRaidChat, msg, sender, e ~= "CHAT_MSG_RAID")
end)

SLASH_LEELSUNIP1 = "/선입"
SLASH_LEELSUNIP2 = "/sunip"
SlashCmdList.LEELSUNIP = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "알리기" or msg == "say" then Announce() return end
    if msg == "시험" or msg == "test" then ns.SunipTest() return end
    if msg == "공대" or msg == "raid" then ns.SunipRaidShow() return end
    if IsInRaid and IsInRaid() then ns.SunipRaidShow() return end
    ns.SunipToggle()
end

----------------------------------------------------------------------
-- 르엘 던전 창이 불러요: 내 선입 넣기 · 빼기 · 지금 파티 선입
----------------------------------------------------------------------
function ns.SunipClaimMine(id, dkey)
    local me = Me()
    if not me then return end
    local cur = Claims()[me]
    if cur and cur.id == id then SetClaim(me, nil, nil) else SetClaim(me, id, dkey) end
end
function ns.SunipMyClaim()
    local me = Me()
    local c = me and Claims()[me]
    return c and c.id or nil
end
function ns.SunipClaimList()
    local out = {}
    for k, c in pairs(Claims()) do out[#out + 1] = { who = k, id = c.id, d = c.d } end
    table.sort(out, function(a, b) return a.who < b.who end)
    return out
end
function ns.SunipItemName(id) return ItemName(id) end
-- 르엘 던전 창: 파티원 목록 · 아무 파티원에게 선입 넣기 / 빼기
function ns.SunipMembers() return Members() end
function ns.SunipClaimFor(who, id, dkey)
    if not id then return end
    if who then
        local cur = Claims()[who]
        if cur and cur.id == id then SetClaim(who, nil, nil) else SetClaim(who, id, dkey) end
    else
        local owner = OwnerOf(id)
        if owner then SetClaim(owner, nil, nil) end
    end
end

----------------------------------------------------------------------
-- 파티 채팅 선입 목록 (P1 토스트 + P3 주사위 카드)
--   "월타 심장, 하늘다리, 오모크 보석,자연어떄,,부네보석 선입입니다~" 같은 파티 · 파티장 채팅을 읽어요
--   지금 던전 드랍과 맞춰 봐요: 찾음 (한 개) · 짐작 (여러 개 · 오타 한 글자) · 모름
----------------------------------------------------------------------
local PL = {}   -- 지역 변수 아끼려고 한 상자에
-- 한글 한 글자 → 초성 · 중성 · 종성 번호
function PL.Jamo(ch)
    if #ch ~= 3 then return nil end
    local b1, b2, b3 = ch:byte(1, 3)
    local cp = (b1 - 0xE0) * 4096 + (b2 - 0x80) * 64 + (b3 - 0x80)
    if cp < 0xAC00 or cp > 0xD7A3 then return nil end
    local s = cp - 0xAC00
    return math.floor(s / 588), math.floor((s % 588) / 28), s % 28
end
-- 모음 무리 (ㅐ ㅒ ㅔ ㅖ · ㅗ ㅛ · ㅜ ㅠ · ㅓ ㅕ · ㅏ ㅑ) 가 같으면 오타로 봐줘요
PL.VF = { [1] = 1, [3] = 1, [5] = 1, [7] = 1, [0] = 2, [2] = 2, [4] = 3, [6] = 3, [8] = 4, [12] = 4, [13] = 5, [17] = 5 }
function PL.Near(a, b)
    if a == b then return true end
    local c1, j1, o1 = PL.Jamo(a); local c2, j2, o2 = PL.Jamo(b)
    if not (c1 and c2) or o1 ~= o2 then return false end
    if c1 == c2 then return true end
    return PL.VF[j1] ~= nil and PL.VF[j1] == PL.VF[j2]
end
-- 줄임말이 이름 안에 순서대로 있나 (오타 한 글자까지 봐줘요) → "exact" / "near" / nil
function PL.Match(abbr, name)
    if InOrder(abbr, name) then return "exact" end
    local a, n = Chars(Norm(abbr)), Chars(Norm(name))
    if #a < 2 then return nil end
    -- 글자 하나만 비슷한 걸로 봐줘요 · 같은 글자로 맞출 수 있으면 그쪽 먼저 (뒤로 돌아가며 찾아요)
    local function Go(i, j, used)
        if j > #a then return true end
        if i > #n then return false end
        if n[i] == a[j] and Go(i + 1, j + 1, used) then return true end
        if not used and n[i] ~= a[j] and PL.Near(n[i], a[j]) and Go(i + 1, j + 1, true) then return true end
        return Go(i + 1, j, used)
    end
    if #n <= 24 and Go(1, 1, false) then return "near" end
    return nil
end
-- 지금 던전 (던전 안 → 르엘 던전에서 고른 던전 → 파티 찾기에서 고른 던전) 의 드랍
function PL.Drops()
    local key = (_G.LeelMap_CurrentDungeonKey and _G.LeelMap_CurrentDungeonKey()) or (ns.DungeonSelKey and ns.DungeonSelKey()) or (ns.LFGCurrentSel and ns.LFGCurrentSel())
    local out = {}
    if key and ns.BiSSunipBosses then
        for _, b in ipairs(ns.BiSSunipBosses(key)) do for _, id in ipairs(b.items) do out[#out + 1] = id end end
    end
    return out, key
end
local SKIP = { "랜드직", "직행", "가실분", "모십니다", "모셔요", "구해요", "구함", "입니다", "갑니다", "주세요" }
function PL.Parse(msg)
    local out = {}
    local plain = msg:gsub("|c[^|]*|H(item:[^|]+)|h%[([^%]]+)%]|h|r", function(h, nm)
        local id = tonumber(h:match("item:(%d+)")); out[#out + 1] = { abbr = nm, id = id }; return ","
    end)
    -- 쉼표 · 「/」 로 나눈 목록인지, 띄어쓰기로 나눈 목록인지 (링크 자리는 빼고 봐요)
    local commaList = (#out > 0 and plain:gsub(",", "", #out) or plain):find("[,/]") or plain:find("·")
    local cut = commaList and "," or " "
    -- 「선입 외 몰차비」 · 「… 파멸톱 외 몰차비」 뒷부분은 따로 (RestOf)
    plain = plain:gsub("선입%s*외%s*[^,/]*", cut):gsub("%s외%s+[^,/]*$", "")
    for _, w in ipairs({ "선입입니다", "선입이에요", "선입이요", "선입요", "선입임", "선입팟", "선입" }) do plain = plain:gsub(w, cut) end
    plain = plain:gsub("[~!%.%(%)%[%]:]", cut)
    local sep = commaList and "[^,/·]+" or "%S+"
    for tok in plain:gmatch(sep) do
        local t = Norm(tok)
        local skip = false
        for _, w in ipairs(SKIP) do if t:find(w, 1, true) then skip = true end end
        local n = #Chars(t)
        if not skip and n >= 2 and n <= 10 then out[#out + 1] = { abbr = t } end
    end
    return out
end
-- 목록 줄임말마다 템 찾기 (맞춘 짝 기억 → 지금 던전 드랍)
function PL.Resolve(list)
    local d = RDB()
    local drops = PL.Drops()
    for _, e in ipairs(list) do
        if not e.id then
            if d.rmap[e.abbr] then e.id = d.rmap[e.abbr]
            else
                local hits, near = {}, nil
                for _, id in ipairs(drops) do
                    local nm = ItemName(id)
                    if nm and not d.rno[e.abbr .. ":" .. id] then
                        local m = PL.Match(e.abbr, nm)
                        if m == "exact" then hits[#hits + 1] = id elseif m == "near" and not near then near = id end
                    end
                end
                if #hits == 1 then e.id = hits[1]; e.how = "found"
                elseif #hits > 1 then e.guess = hits[1]; e.how = "guess"
                elseif near then e.guess = near; e.how = "guess" end
            end
        else e.how = "found" end
    end
end
local ptoast
function PL.Toast(L0)
    if not ptoast then
        ptoast = CreateFrame("Button", "LeelUI_SunipPartyToast", UIParent); ptoast.leelKeep = true
        ptoast:SetSize(360, 70); ptoast:SetPoint("TOP", 0, -130); ptoast:SetFrameStrata("HIGH"); ptoast:Hide()
        if ns.RoundPlate then ns.RoundPlate(ptoast, 16, { 0.09, 0.07, 0.06 }, { PINK[1], PINK[2], PINK[3] }) end
        ptoast.t = ns.Font(ptoast, 14, PINK); ptoast.t:SetPoint("TOP", 0, -10)
        ptoast.s = ns.Font(ptoast, 10.5, DIM); ptoast.s:SetPoint("TOP", ptoast.t, "BOTTOM", 0, -3)
        ptoast.c = ns.Font(ptoast, 11.5, { 1, 1, 1 }); ptoast.c:SetPoint("TOP", ptoast.s, "BOTTOM", 0, -6); ptoast.c:SetWidth(336); ptoast.c:SetWordWrap(true)
        ptoast:SetScript("OnClick", function(self) self:Hide(); if ns.DungeonOpen then ns.DungeonOpen("home") end end)
        ptoast:SetScript("OnUpdate", function(self) if GetTime() > (self.till or 0) then self:Hide() end end)
    end
    local parts = {}
    for _, e in ipairs(L0.items) do
        if e.how == "found" then parts[#parts + 1] = "|cffffd36b" .. e.abbr .. "|r"
        elseif e.how == "guess" then parts[#parts + 1] = "|cffd8b878" .. e.abbr .. "(" .. L("짐작") .. ")|r"
        else parts[#parts + 1] = "|cff8a8a8a" .. e.abbr .. "?|r" end
    end
    ptoast.t:SetText((L("파티 선입 목록을 받았어요 · %d개")):format(#L0.items))
    ptoast.s:SetText((L0.by or "?") .. (L0.rest and (" · " .. L("선입 외") .. " = " .. L0.rest) or "") .. " · " .. L("이 던전 드랍과 맞춰 봤어요"))
    ptoast.c:SetText(table.concat(parts, "  "))
    ptoast:SetHeight(58 + (ptoast.c:GetStringHeight() or 14))
    ptoast.till = GetTime() + 10; ptoast:Show()
end
function PL.OnChat(msg, sender)
    if not (IsInGroup() and not IsInRaid()) or type(msg) ~= "string" or Secret(msg) or type(sender) ~= "string" or Secret(sender) then return end
    if not msg:find("선입") then return end
    if msg:find("르엘 선입", 1, true) then return end      -- 르엘이 쓴 줄은 보드로 이미 받아요
    local d = RDB()
    local list = PL.Parse(msg)
    if #list < 2 then
        -- 「선입 외 몰차비」 만 따로 온 경우
        local rest = RestOf(msg)
        if rest and d.partyList and KeyOf(sender) == d.partyList.by then d.partyList.rest = rest end
        return
    end
    PL.Resolve(list)
    d.partyList = { by = KeyOf(sender), t = time(), items = list, rest = RestOf(msg) }
    PL.Toast(d.partyList)
    if ns.DungeonRepaint then ns.DungeonRepaint() end
end
-- 공격대 모집 글처럼 남이 쓴 글에서 선입 목록만 읽어요 (알림 · 기억 없이) · 르엘 던전에서 고른 곳 템과 맞춰요
function ns.SunipParseList(msg)
    if type(msg) ~= "string" or Secret(msg) then return {} end
    local list = PL.Parse(msg)
    if #list > 0 then PL.Resolve(list) end
    return list
end
-- 르엘 던전 드랍 목록: 이 템이 파티 목록에 있나 → 줄임말 (찾음) · 줄임말 + 짐작
function ns.SunipPartyOf(id)
    local d = ns.db and ns.db.sunip
    local L0 = d and d.partyList
    if not (L0 and id) then return nil end
    for _, e in ipairs(L0.items) do
        if e.id == id or (d.rmap and d.rmap[e.abbr] == id) then return e.abbr, false end
    end
    for _, e in ipairs(L0.items) do if e.guess == id then return e.abbr, true end end
end
-- 주사위 카드 (P3)
local plastGuess = {}
function ns.SunipPartyRec(link)
    local d = RDB()
    local L0 = d.partyList
    if not (L0 and IsInGroup() and not IsInRaid()) then return nil end
    local id = ItemIDOf(link); if not id then return nil end
    for _, e in ipairs(L0.items) do
        if e.id == id or d.rmap[e.abbr] == id then plastGuess[link] = nil; return "pass", PINK, (L("파티 선입 · %s · 포기해요")):format(e.abbr) end
    end
    local name = ItemName(id)
    for _, e in ipairs(L0.items) do
        local m = (e.guess == id and "near") or (name and not d.rmap[e.abbr] and not d.rno[e.abbr .. ":" .. id] and PL.Match(e.abbr, name))
        if m then
            plastGuess[link] = { abbr = e.abbr, id = id }
            return "pass", { 1, 0.83, 0.42 }, (L("파티 선입일 수도 있어요 · %s · 누르면 맞아요")):format(e.abbr)
        end
    end
    if L0.rest then return "greed", { 1, 0.83, 0.42 }, (L("%s · 선입 목록에 없어요")):format(L0.rest) end
    return nil
end
do  -- 카드 「…수도 있어요」 누르기: 공대와 같은 길로 (맞춘 짝은 같이 기억해요)
    local oConfirm, oGuessOf = ns.SunipRaidConfirm, ns.SunipRaidGuessOf
    function ns.SunipRaidConfirm(link, yes)
        local g = link and plastGuess[link]
        if g then
            local d = RDB()
            if yes then d.rmap[g.abbr] = g.id else d.rno[g.abbr .. ":" .. g.id] = true end
            plastGuess[link] = nil
            if ns.DungeonRepaint then ns.DungeonRepaint() end
            return true
        end
        return oConfirm and oConfirm(link, yes)
    end
    function ns.SunipRaidGuessOf(link) return (link and plastGuess[link]) or (oGuessOf and oGuessOf(link)) end
    -- 주사위 추천: 파티 선입 보드 → 공대 목록 → 파티 채팅 목록
    local oRaidRec = ns.SunipRaidRec
    function ns.SunipRaidRec(link)
        local a, b, c = nil, nil, nil
        if oRaidRec then a, b, c = oRaidRec(link) end
        if a then return a, b, c end
        return ns.SunipPartyRec(link)
    end
end
do
    local pev = CreateFrame("Frame")
    for _, e in ipairs({ "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "GROUP_ROSTER_UPDATE" }) do pcall(pev.RegisterEvent, pev, e) end
    pev:SetScript("OnEvent", function(_, e, msg, sender)
        if e == "GROUP_ROSTER_UPDATE" then
            if (not IsInGroup() or IsInRaid()) and ns.db and ns.db.sunip then ns.db.sunip.partyList = nil end
            return
        end
        pcall(PL.OnChat, msg, sender)
    end)
end

-- 르엘 주사위(단독판)가 쓰는 선입 문: 주사위 카드 선입 추천 · 선입 보드 미리 보기
--   (함수가 뒤에서 바뀌기도 해서 부를 때 찾아요)
_G.LeelDungeon_Sunip = {
    RollRec = function(...) if ns.SunipRollRec then return ns.SunipRollRec(...) end end,
    RaidConfirm = function(...) if ns.SunipRaidConfirm then return ns.SunipRaidConfirm(...) end end,
    RaidGuessOf = function(...) if ns.SunipRaidGuessOf then return ns.SunipRaidGuessOf(...) end end,
    Peek = function(...) if ns.SunipPeek then return ns.SunipPeek(...) end end,
    PeekOver = function(...) if ns.SunipPeekOver then return ns.SunipPeekOver(...) end end,
    Toggle = function(...) if ns.SunipToggle then return ns.SunipToggle(...) end end,
}

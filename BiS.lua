-- LeelUI / BiS.lua  (시험 중)
-- 르엘 BiS: 칸마다 제일 좋은 템 하나 · 얻는 법 · 대신 낄 것 · 얻는 곳별로 묶어 보기
--   * 세트 탭: WoWSims Forever 가 시뮬로 맞춘 장비 세트 (BiSData.lua · MIT)
--   * 능력치 추천: WoWSims 세트가 없는 역할만 · 60레벨 템 중 르엘 장비 무게(Gear.lua)로 제일 높은 것
--   * 던전 경로 보기 = 르엘 지도 던전 경로에서 그 템이 나오는 곳을 금빛으로
-- 열기: /르엘bis · /leelbis · 캐릭터 창 오른쪽 위 "BiS" 단추

local _, ns = ...
-- 색: 르엘 던전 창이 와우 모양이면 분홍 대신 금색 (ns.WowOn · 다시 불러오기 뒤에)
local C = setmetatable({}, { __index = function(_, k)
    local w = ns.WowOn and ns.WowOn() and ns.C_WOW and ns.C_WOW[k]
    if w then return w end
    return ns.C[k]
end })
local L = function(s) return ns.L and ns.L(s) or s end
local B   -- ns.BiSData (BiSData.lua)
-- 얻는 곳 바로잡기 (2026-12): 같은 지역을 나눠 쓰는 던전(혈투의 전장 · 검은바위 첨탑)에서 날개가 틀린 몹 · 우두머리 자리가 빠진 몹
--   [몹 번호] = { 맞는 던전, 경로 멈춤 }
do
    local FIX = {
        [14324] = { "diremaul_north", 6 },   -- 공물 (정찰병 초루쉬) → 혈투의 전장 북쪽
        [14349] = { "diremaul_west", 6 },    -- 핌기브 → 혈투의 전장 서쪽 (군주 헬누라스 방)
        [10339] = { "upperblackrock", 5 },   -- 기스 → 검은바위 첨탑 상층 (렌드 싸움)
        [10899] = { "upperblackrock", 3 },   -- 고랄루크 앤빌크랙 → 검은바위 첨탑 상층
        [16080] = { "upperblackrock", 0 },   -- 모르 그레이후프 → 검은바위 첨탑 상층
        -- 경로 지도에 다른 이름으로 실린 우두머리 (그 우두머리 멈춤으로)
        [643] = { "deadmines", 3 },          -- 스니드 (스니드의 벌목기)
        [250660] = { "ruinsoflordaeron", 2 }, -- 남작 = 도살자
        [261316] = { "hallofthanes", 2 },    -- 마그마투스 = 인퍼르누스
    }
    local D = ns.BiSData
    for _, t in pairs(D and D.items or {}) do
        for _, src in ipairs(t[13] or {}) do
            local f = src[1] == "d" and FIX[src[2]]
            if f then src[4], src[5] = f[1], f[2] end
        end
    end
end
-- 이 게임 버전엔 GetItemInfo · GetItemInfoInstant 가 C_Item 안에만 있어요
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant

local GREEN, GOLD, RED, BLUE, DIM = { 0.50, 0.86, 0.60 }, { 0.96, 0.78, 0.42 }, { 1, 0.54, 0.54 }, { 0.55, 0.82, 1 }, { 0.66, 0.57, 0.56 }
local SRC_COL = { d = { 0.95, 0.63, 0.63 }, q = GREEN, v = BLUE, c = GOLD, r = { 0.79, 0.65, 1 }, p = DIM, w = { 0.95, 0.63, 0.63 }, x = DIM }
local SRC_NAME = { d = "드랍", q = "퀘스트", v = "상인", c = "제작", r = "평판", p = "PvP", w = "드랍", x = "?" }

local function DB()
    ns.db.bis = ns.db.bis or {}
    local d = ns.db.bis
    d.set = d.set or {}
    if d.hideOn == nil then d.hideOn = true end
    d.pins = d.pins or {}                      -- [칸 번호 1~17] = 아이템: 내가 고른 목표 (BiS 대신)
    if d.pin then d.pin = nil end              -- 옛 한 개짜리 고정은 버려요
    return d
end

-- % 글자: 지금 낀 게 거의 0점이면 %가 수천이 나와서 (+6677%) 200% 넘으면 "크게 좋아요"로
local function Pct(p, dec)
    if not p then return "" end
    if p >= 200 then return L("+200%↑") end
    if p <= -95 then return L("−95%↓") end
    return (dec and "%+.1f%%" or "%+.0f%%"):format(p)
end
ns.BiSPct = Pct

----------------------------------------------------------------------
-- 칸: wowsims 순서 1~17 → 캐릭터 칸 · 아이템 종류
----------------------------------------------------------------------
local ROWS = {
    { inv = 1,  type = 1,  name = "머리" }, { inv = 2,  type = 2,  name = "목" }, { inv = 3,  type = 3,  name = "어깨" },
    { inv = 15, type = 4,  name = "등" },   { inv = 5,  type = 5,  name = "가슴" }, { inv = 9,  type = 6,  name = "손목" },
    { inv = 10, type = 7,  name = "손" },   { inv = 6,  type = 8,  name = "허리" }, { inv = 7,  type = 9,  name = "다리" },
    { inv = 8,  type = 10, name = "발" },   { inv = 11, type = 11, name = "반지" }, { inv = 12, type = 11, name = "반지" },
    { inv = 13, type = 12, name = "장신구" }, { inv = 14, type = 12, name = "장신구" },
    { inv = 16, type = 13, name = "무기" }, { inv = 17, type = 13, name = "보조" }, { inv = 18, type = 14, name = "원거리" },
}
local PROF = { [1] = "연금술", [2] = "대장기술", [3] = "마법부여", [4] = "기계공학", [5] = "약초채집", [8] = "가죽세공", [9] = "채광", [10] = "무두질", [11] = "재봉" }
local PROF_EN = { [1] = "Alchemy", [2] = "Blacksmithing", [3] = "Enchanting", [4] = "Engineering", [5] = "Herbalism", [8] = "Leatherworking", [9] = "Mining", [10] = "Skinning", [11] = "Tailoring" }

----------------------------------------------------------------------
-- 내 캐릭터: 직업 · 진영 · 레벨 · 쓸 수 있는 갑옷과 무기
----------------------------------------------------------------------
-- 다른 직업 보기: AS = { cls = "WARRIOR", cid = 1, role = "tank" } · nil = 내 캐릭터
local AS
local CLS_ICON = { WARRIOR = "cls_warrior", PALADIN = "cls_paladin", HUNTER = "cls_hunter", ROGUE = "cls_rogue", PRIEST = "cls_priest",
    SHAMAN = "cls_shaman", MAGE = "cls_mage", WARLOCK = "cls_warlock", DRUID = "cls_druid" }
-- 특성 아이콘: 세트 이름 첫 단어 → 아이콘 · 없으면 역할로
local SPEC_ICON = {
    ["조화"] = "Spell_Nature_StarFall", ["고양이"] = "Ability_Druid_CatForm", ["곰"] = "Ability_Racial_BearForm", ["회복"] = "Spell_Nature_HealingTouch",
    ["포탑"] = "Ability_Marksmanship", ["위브"] = "Ability_Marksmanship", ["근접"] = "Ability_Hunter_SwiftStrike", ["야수"] = "Ability_Hunter_BeastTaming",
    ["냉기"] = "Spell_Frost_FrostBolt02", ["비전"] = "Spell_Holy_MagicalSentry", ["화염"] = "Spell_Fire_FireBolt02",
    ["징벌"] = "Spell_Holy_AuraOfLight", ["보호"] = "Spell_Holy_DevotionAura", ["암흑"] = "Spell_Shadow_ShadowWordPain", ["수양"] = "Spell_Holy_WordFortitude",
    ["암살"] = "Ability_Rogue_Eviscerate", ["잠행"] = "Ability_Stealth", ["전투"] = "Ability_BackStab",
    ["정기"] = "Spell_Nature_Lightning", ["고양"] = "Spell_Nature_LightningShield", ["복원"] = "Spell_Nature_MagicImmunity",
    ["SM/파멸"] = "Spell_Shadow_DeathCoil", ["고통"] = "Spell_Shadow_DeathCoil", ["악마"] = "Spell_Shadow_Metamorphosis", ["파괴"] = "Spell_Shadow_RainOfFire",
    ["무기"] = "Ability_Warrior_SavageBlow", ["분노"] = "Ability_Warrior_InnerRage", ["방어"] = "INV_Shield_06",
}
local ROLE_ICON = {
    DRUID = { caster = "Spell_Nature_StarFall", melee = "Ability_Druid_CatForm", tank = "Ability_Racial_BearForm", healer = "Spell_Nature_HealingTouch" },
    WARRIOR = { melee = "Ability_Warrior_InnerRage", tank = "INV_Shield_06" },
    PALADIN = { healer = "Spell_Holy_HolyBolt", tank = "Spell_Holy_DevotionAura", melee = "Spell_Holy_AuraOfLight" },
    HUNTER = { ranged = "Ability_Marksmanship", melee = "Ability_Hunter_SwiftStrike" },
    ROGUE = { melee = "Ability_BackStab" },
    PRIEST = { healer = "Spell_Holy_HolyBolt", caster = "Spell_Shadow_ShadowWordPain" },
    SHAMAN = { caster = "Spell_Nature_Lightning", melee = "Spell_Nature_LightningShield", healer = "Spell_Nature_MagicImmunity" },
    MAGE = { caster = "Spell_Fire_FireBolt02" }, WARLOCK = { caster = "Spell_Shadow_DeathCoil" },
}
local function SpecIcon(cls, role, label)
    local w = type(label) == "string" and label:match("^(%S+)")
    if w and w:find("%(") then w = nil end
    local ic = (w and SPEC_ICON[w]) or (w == "신성" and "Spell_Holy_HolyBolt") or (ROLE_ICON[cls] and ROLE_ICON[cls][role])
    return ic and ("Interface\\Icons\\" .. ic) or nil
end
local function ClassName(cls)
    local t = LOCALIZED_CLASS_NAMES_MALE
    local n = type(t) == "table" and t[cls]
    return type(n) == "string" and n or cls
end
local function MyRole() return (AS and AS.role) or (ns.GearRole and ns.GearRole()) or "melee" end
local function Me()
    if AS then
        return AS.cls, AS.cid, 0, UnitLevel("player") or 60
    end
    local _, cls, cid = UnitClass("player")
    local fac = UnitFactionGroup("player")
    return cls, cid, fac == "Alliance" and 1 or fac == "Horde" and 2 or 0, UnitLevel("player") or 1
end
-- 갑옷: [직업] = { [종류] = 배우는 레벨 } (1 천 · 2 가죽 · 3 사슬 · 4 판금)
local ARMOR = {
    WARRIOR = { 1, 1, 1, 40 }, PALADIN = { 1, 1, 1, 40 }, HUNTER = { 1, 1, 40 }, SHAMAN = { 1, 1, 40 },
    ROGUE = { 1, 1 }, DRUID = { 1, 1 }, PRIEST = { 1 }, MAGE = { 1 }, WARLOCK = { 1 },
}
-- 무기 종류 (1 도끼 2 단검 3 장착 4 둔기 5 보조 장비 6 장창 7 방패 8 지팡이 9 검)
local WEAPON = {
    WARRIOR = { [1] = 1, [2] = 1, [3] = 1, [4] = 1, [6] = 1, [7] = 1, [8] = 1, [9] = 1 },
    PALADIN = { [1] = 1, [4] = 1, [5] = 1, [6] = 1, [7] = 1, [9] = 1 },
    HUNTER  = { [1] = 1, [2] = 1, [3] = 1, [6] = 1, [8] = 1, [9] = 1 },
    ROGUE   = { [2] = 1, [3] = 1, [4] = 1, [9] = 1 },
    PRIEST  = { [2] = 1, [4] = 1, [5] = 1, [8] = 1 },
    SHAMAN  = { [1] = 1, [2] = 1, [3] = 1, [4] = 1, [5] = 1, [7] = 1, [8] = 1 },
    MAGE    = { [2] = 1, [5] = 1, [8] = 1, [9] = 1 },
    WARLOCK = { [2] = 1, [5] = 1, [8] = 1, [9] = 1 },
    DRUID   = { [2] = 1, [3] = 1, [4] = 1, [5] = 1, [6] = 1, [8] = 1 },
}
-- 원거리 (1 활 2 석궁 3 총 4 투척 5 마법봉 6 우상 7 성서 8 토템)
local RANGED = {
    WARRIOR = { [1] = 1, [2] = 1, [3] = 1, [4] = 1 }, HUNTER = { [1] = 1, [2] = 1, [3] = 1, [4] = 1 }, ROGUE = { [1] = 1, [2] = 1, [3] = 1, [4] = 1 },
    PRIEST = { [5] = 1 }, MAGE = { [5] = 1 }, WARLOCK = { [5] = 1 }, DRUID = { [6] = 1 }, PALADIN = { [7] = 1 }, SHAMAN = { [8] = 1 },
}
local DUAL = { WARRIOR = true, ROGUE = true, HUNTER = true, SHAMAN = true }

-- 아이템 줄: { 종류, 갑옷, 무기, 손, 원거리, 착용 레벨, 아이템 레벨, 품질, 능력치, 초당 공격력, 직업 제한, 진영, 얻는 곳 }
local function It(id) return B and B.items[id] end

-- 이 직업 · 진영이 끼는 템인지 (레벨은 따로)
local function Fits(t, cls, cid, fac)
    if t[11] ~= 0 and bit.band(t[11], bit.lshift(1, cid)) == 0 then return false end
    if t[12] ~= 0 and fac ~= 0 and t[12] ~= fac then return false end
    local ty = t[1]
    if ty == 1 or ty == 3 or ty == 5 or (ty >= 6 and ty <= 10) then
        if t[2] > 0 and not (ARMOR[cls] and ARMOR[cls][t[2]]) then return false end
    elseif ty == 13 then
        if t[3] > 0 and not (WEAPON[cls] and WEAPON[cls][t[3]]) then return false end
    elseif ty == 14 then
        if t[5] > 0 and not (RANGED[cls] and RANGED[cls][t[5]]) then return false end
    end
    -- 얻는 곳이 다른 진영 것뿐이면 빼요
    local any = false
    for _, s in ipairs(t[13]) do
        local f = (s[1] == "q" or s[1] == "v") and s[4] or (s[1] == "r" and s[4]) or 0
        if f == 0 or fac == 0 or f == fac then any = true break end
    end
    return any or #t[13] == 0
end
-- 끼려면 몇 레벨이 필요한지 (갑옷 숙련 포함)
local function NeedLevel(t, cls)
    local lv = t[6] or 0
    local ty = t[1]
    if (ty == 1 or ty == 3 or ty == 5 or (ty >= 6 and ty <= 10)) and t[2] > 0 then
        local al = ARMOR[cls] and ARMOR[cls][t[2]] or 1
        if al > lv then lv = al end
    end
    return lv
end

----------------------------------------------------------------------
-- 점수: Gear.lua 와 같은 무게
----------------------------------------------------------------------
local statCache = {}
local dropCache   -- 던전 드랍 (아래에서 채워요)
local SCHOOL = { ARC = true, FIRE = true, FROST = true, HOLY = true, NAT = true, SHAD = true }
local function Stats(id, sfx)
    local ck = sfx and sfx > 0 and (id .. ":" .. sfx) or id
    local c = statCache[ck]
    if c then return c end
    local t = It(id)
    c = { stats = {} }
    if t then
        local cls = Me()
        local text = t[9]
        -- 무작위 속성 ("마법의" 같은): 세트에 쓰인 것만 능력치를 알아요
        local sx = sfx and sfx > 0 and B.sfx and B.sfx[id .. ":" .. sfx]
        if sx then text = text .. " " .. sx[1] end
        for k0, v0 in text:gmatch("(%u+%d?)=([%d%.%-]+)") do
            local k, v = k0, tonumber(v0)
            if SCHOOL[k] then k = "SPD"; v = v * 0.5          -- 한 계열 주문 피해: 반만 쳐요
            elseif k == "FAP" then k = (cls == "DRUID") and "AP" or nil end
            if k then c.stats[k] = (c.stats[k] or 0) + v end
        end
        if t[10] and t[10] > 0 then c.dps = t[10] end
    end
    statCache[ck] = c
    return c
end
local function Score(id, sfx)
    if not ns.GearScore then return 0 end
    local t = It(id)
    ns.GearAs = AS
    local ok, s = pcall(ns.GearScore, Stats(id, sfx), t and t[1] == 14 and "ranged" or nil)
    ns.GearAs = nil
    return ok and s or 0
end
local eqCache = {}
local function EqScore(inv)
    if AS then return nil end   -- 다른 직업을 볼 땐 내 장비와 비교하지 않아요
    if eqCache[inv] ~= nil then return eqCache[inv] or nil end
    local s = ns.GearScoreSlot and ns.GearScoreSlot(inv)
    eqCache[inv] = s or false
    return s
end
local function EqID(inv) return GetInventoryItemID and GetInventoryItemID("player", inv) end
local function Gain(id, inv, sfx)
    local s, e = Score(id, sfx), EqScore(inv)
    if not e or e <= 0 then return nil, s end
    return (s - e) / math.max(e, 1) * 100, s
end

-- 가방에 있나
local function InBags(id)
    local get = C_Container and C_Container.GetContainerItemID or GetContainerItemID
    local num = C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
    if not (get and num) then return false end
    for bag = 0, 4 do
        for s = 1, num(bag) or 0 do if get(bag, s) == id then return true end end
    end
    return false
end

----------------------------------------------------------------------
-- 이름: 게임 · Questie 한국어, 없으면 영어
----------------------------------------------------------------------
local QDB, ZDB
local function Questie()
    if QDB ~= nil then return QDB, ZDB end
    local QL = _G.QuestieLoader
    if not QL then return nil end
    local ok1, q = pcall(QL.ImportModule, QL, "QuestieDB")
    local ok2, z = pcall(QL.ImportModule, QL, "ZoneDB")
    if ok1 and q and q.QueryNPCSingle then QDB = q; ZDB = ok2 and z or nil end
    return QDB, ZDB
end
local function ZoneName(id, dkey)
    -- 던전 드랍이면 게임 파티 찾기와 같은 던전 이름으로 (Leel Map 던전 자료 · "스트라솔름 (정문)" · "검은바위 첨탑 상층" …)
    if type(dkey) == "string" and dkey ~= "" then
        local LD = _G.LeelMapDungeonData
        for _, d in ipairs(LD and LD.dungeons or {}) do
            if d.key == dkey then return ((ns.EnOn and ns.EnOn()) and d.en or d.ko) or "" end
        end
    end
    if not id or id == 0 then return "" end
    local n = C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(id)
    if type(n) == "string" and n ~= "" then return n end
    return B.zone[id] or ""
end
local function NpcName(id)
    local q = Questie()
    if q then local ok, n = pcall(q.QueryNPCSingle, id, "name"); if ok and type(n) == "string" and n ~= "" then return n end end
    return B.npc[id] or ("NPC " .. id)
end
local function QuestName(id)
    local n = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
    if type(n) == "string" and n ~= "" then return n end
    local q = Questie()
    if q and q.QueryQuestSingle then local ok, v = pcall(q.QueryQuestSingle, id, "name"); if ok and type(v) == "string" and v ~= "" then return v end end
    return B.quest[id] or ("퀘스트 " .. id)
end
local function RepName(id)
    if GetFactionInfoByID then local n = GetFactionInfoByID(id); if type(n) == "string" then return n end end
    return "평판 " .. id
end
local function Standing(lv) local s = _G["FACTION_STANDING_LABEL" .. lv]; return type(s) == "string" and s or tostring(lv) end
local function ProfName(p) return (ns.EnOn and ns.EnOn()) and PROF_EN[p] or PROF[p] or "?" end

-- 내 전문 기술 (이름 → 숙련도)
local profs
local function MyProfs()
    if profs then return profs end
    profs = {}
    if GetNumSkillLines then
        for i = 1, GetNumSkillLines() do
            local n, hdr, _, rank = GetSkillLineInfo(i)
            if n and not hdr then profs[n] = rank or 0 end
        end
    end
    return profs
end
local function HasProf(p)
    local my = MyProfs()
    return my[PROF[p] or ""] or my[PROF_EN[p] or ""]
end

----------------------------------------------------------------------
-- 얻는 곳: 대표 하나 고르기 · 막힘 · 설명 줄
----------------------------------------------------------------------
local ORDER = { v = 1, q = 2, d = 3, c = 4, r = 5, w = 6, p = 7, x = 8 }
local WORLD = { "w" }
local function MainSource(t, fac)
    local best
    for _, s in ipairs(t[13]) do
        local k = s[1]
        local f = (k == "q" or k == "v" or k == "r") and s[4] or 0
        local raid = (k == "d" and s[6] == 1) or (k == "q" and s[5] == 1)
        if (f == 0 or fac == 0 or f == fac) and not raid then
            if not best or ORDER[k] < ORDER[best[1]] then best = s end
        end
    end
    if best or t[13][1] then return best or t[13][1] end
    -- 얻는 곳이 없는 템: 클래식의 월드 드랍 (아무 몹 · 무작위 속성 템이 많아요)
    return WORLD
end
-- 지금 못 쓰는 이유 (빨간 배지) · 없으면 nil
local function Blocked(id, cls, lv)
    local t = It(id)
    if not t then return nil end
    local need = NeedLevel(t, cls)
    if need > lv then return (L("%d레벨")):format(need) end
    local s = MainSource(t, select(3, Me()))
    if s and s[1] == "r" and GetFactionInfoByID then
        local _, _, standing = GetFactionInfoByID(s[2])
        if type(standing) == "number" and standing < s[3] then return (L("평판 %s")):format(Standing(s[3])) end
    end
    return nil
end
-- 얻는 곳 짧은 한 줄
local function Join(a, b) if not a or a == "" then return b or "" end if not b or b == "" then return a end return a .. " · " .. b end
local function SourceLine(s)
    if not s then return L("얻는 곳 모름") end
    local k = s[1]
    if k == "d" then
        local z = ZoneName(s[3], s[4])
        if s[2] and s[2] > 0 then return Join(z, NpcName(s[2])) end
        return z ~= "" and Join(z, L("아무 몹")) or L("월드 드랍 · 경매장")
    elseif k == "q" then return Join(ZoneName(s[3]), QuestName(s[2]))
    elseif k == "v" then return Join(ZoneName(s[3]), NpcName(s[2]))
    elseif k == "c" then return ProfName(s[2]) .. " · " .. L("경매장에도 있어요")
    elseif k == "r" then return RepName(s[2]) .. " · " .. Standing(s[3])
    elseif k == "w" then return L("월드 드랍 · 아무 몹 · 경매장")
    else return L("PvP 보상") end
end

----------------------------------------------------------------------
-- 세트 · 칸별 목표 고르기
----------------------------------------------------------------------
local function SetsFor(cls, role)
    local out = {}
    for i, s in ipairs(B.sets) do if s[1] == cls and s[2] == role then out[#out + 1] = i end end
    return out
end
----------------------------------------------------------------------
-- 내 세트 (시안 HI): 직업마다 이름 붙인 세트 여러 개
--   db.mysets[직업] = { { name = "던전 졸업용", s = { [칸 번호] = { 1순위, 대체, 대체 ... } } }, ... }
--   db.mine[직업 .. 역할] = 지금 보는 내 세트 번호 (없으면 WoWSims 세트)
----------------------------------------------------------------------
-- 고른 세트(WoWSims 몇 번 · 내 세트 몇 번)는 캐릭터마다 따로 기억해요
--   예전 값(직업 + 역할 하나로 계정 전체 공유)은 이 캐릭에 아직 고른 게 없을 때만 읽어요
local function SelKey(cls, role)
    local n = UnitName and UnitName("player")
    if AS or not n or n == "" then return cls .. role end
    return n .. "-" .. ((GetRealmName and GetRealmName()) or "") .. ":" .. cls .. role
end
local function PickedSet(db, cls, role)
    db.set = db.set or {}
    local v = db.set[SelKey(cls, role)]
    if v == nil then v = db.set[cls .. role] end
    return v or 1
end
local function SetPickedSet(db, cls, role, i)
    db.set = db.set or {}
    db.set[SelKey(cls, role)] = i
end
local function MySets(cls)
    local d = DB()
    d.mysets = d.mysets or {}
    cls = cls or Me()
    d.mysets[cls] = d.mysets[cls] or {}
    return d.mysets[cls]
end
local function ActiveMine()
    local d = DB()
    d.mine = d.mine or {}
    local cls = Me()
    local k = SelKey(cls, MyRole())
    local i = d.mine[k]
    if i == nil then i = d.mine[cls .. MyRole()] end   -- 예전 공유 값
    local l = MySets(cls)
    if type(i) == "number" and l[i] then return l[i], i end
end
local function SetMine(i)
    local d = DB(); d.mine = d.mine or {}
    d.mine[SelKey(Me(), MyRole())] = i or false   -- false = 이 캐릭은 WoWSims 세트를 골랐어요
end
-- 이 템이 들어갈 칸 번호 (반지 · 장신구는 두 칸 · 무기는 주무기 / 보조)
local function SlotRows(id)
    local t = It(id)
    if not t then return {} end
    local out = {}
    for ri, r in ipairs(ROWS) do
        if r.type == t[1] then
            if t[1] == 13 then
                local off = t[4] == 3 or t[3] == 5 or t[3] == 7
                if (r.inv == 17) == off then out[#out + 1] = ri end
            else out[#out + 1] = ri end
        end
    end
    if #out == 0 then for ri, r in ipairs(ROWS) do if r.type == t[1] then out[1] = ri break end end end
    return out
end
-- 내 세트에서 이 템 자리: 칸 번호 · 순서 (1 = 1순위)
local function MineRank(id, set)
    set = set or ActiveMine()
    if not set then return end
    for ri, l in pairs(set.s) do for k, x in ipairs(l) do if x == id then return ri, k end end end
end
local function MineCount(set)
    local n = 0
    for _, l in pairs(set.s) do if l[1] then n = n + 1 end end
    return n
end
-- 내 세트에 넣기: first = 1순위 (앞 1순위는 대체로 밀려요) · 아니면 대체 맨 뒤
local mineUndo
local function MineRemove(set, id)
    for ri, l in pairs(set.s) do for k = #l, 1, -1 do if l[k] == id then table.remove(l, k) end end end
end
local function MinePut(set, id, first)
    local copy = {}
    for ri, l in pairs(set.s) do copy[ri] = { unpack(l) } end
    mineUndo = { set = set, s = copy }
    MineRemove(set, id)
    local rs = SlotRows(id)
    local ri = rs[1]
    -- 두 칸짜리 (반지 · 장신구): 빈 칸 먼저
    if #rs > 1 then for _, x in ipairs(rs) do if not (set.s[x] and set.s[x][1]) then ri = x break end end end
    if not ri then return end
    set.s[ri] = set.s[ri] or {}
    if first then table.insert(set.s[ri], 1, id) else table.insert(set.s[ri], id) end
    while #set.s[ri] > 7 do table.remove(set.s[ri]) end
    return ri
end
local function MineUndo()
    if not mineUndo then return end
    mineUndo.set.s = mineUndo.s; mineUndo = nil
end
local function NewMine(name, fromRows)
    local l = MySets()
    local set = { name = name, s = {} }
    if fromRows then for _, row in ipairs(fromRows) do if row.target then set.s[row.idx] = { row.target } end end end
    l[#l + 1] = set
    SetMine(#l)
    return set
end
-- PvP (전장 평판 · 계급 상인) 템: 레벨업 추천에선 빼요
local PVP_NPC = { [14753] = 1, [14754] = 1, [15126] = 1, [15127] = 1, [13216] = 1, [13217] = 1, [13218] = 1, [13219] = 1,
    [12781] = 1, [12782] = 1, [12783] = 1, [12784] = 1, [12785] = 1, [12786] = 1, [12787] = 1, [12788] = 1, [12789] = 1, [12790] = 1, [12791] = 1, [12792] = 1, [12793] = 1, [12794] = 1, [12795] = 1, [12796] = 1, [12797] = 1, [12798] = 1, [12799] = 1, [12805] = 1, [14581] = 1 }
local PVP_REP = { [509] = 1, [510] = 1, [729] = 1, [730] = 1, [889] = 1, [890] = 1 }
local function IsPvP(t)
    for _, s in ipairs(t[13]) do
        if s[1] == "p" or (s[1] == "v" and PVP_NPC[s[2]]) or (s[1] == "r" and PVP_REP[s[2]]) or ((s[1] == "q" or s[1] == "v") and s[3] == 2597) then return true end
    end
    return false
end
-- 레벨업: 칸마다 후보 (점수 순)
local candCache = {}
local function Candidates(ty, maxLv, cls, cid, fac, hand)
    local key = ty .. ":" .. maxLv .. ":" .. (hand or "") .. ":" .. cls .. ":" .. MyRole()
    if candCache[key] then return candCache[key] end
    local list = {}
    for id, t in pairs(B.items) do
        -- 아직 안 열린 단계 (안퀴라즈 전쟁 퀘 같은) 템은 빼요
        if t[1] == ty and (t[14] or 1) <= (B.phase or 1) and Fits(t, cls, cid, fac) and NeedLevel(t, cls) <= maxLv then
            local ok = true
            if ty == 13 then
                local h, w = t[4], t[3]
                if hand == "main" then ok = h == 1 or h == 2 or h == 4
                elseif hand == "off" then ok = h == 3 or (h == 2 and DUAL[cls]) or w == 5 or w == 7 end
                if ok and h == 4 and cls == "SHAMAN" and not (w == 1 or w == 4 or w == 8) then ok = false end
            end
            local src = MainSource(t, fac)
            if ok and src and not IsPvP(t) and not (src[1] == "d" and src[6] == 1) and not (src[1] == "q" and src[5] == 1) and src[1] ~= "p" then
                list[#list + 1] = { id = id, s = Score(id) }
            end
        end
    end
    table.sort(list, function(a, b) return a.s > b.s end)
    candCache[key] = list
    return list
end

-- 줄 만들기: { row, inv, target, status("on"|"bag"|"no"), blocked, alts, twohand }
local function BuildRows(db)
    B = B or ns.BiSData
    local cls, cid, fac, lv = Me()
    local role = MyRole()
    local rows = {}
    -- 탭은 하나: WoWSims 세트가 있으면 세트 · 없으면 능력치 추천 (60레벨 기준)
    local sets = SetsFor(cls, role)
    local mode = #sets > 0 and "set" or "lv"
    local set
    if mode == "set" then
        local pick = PickedSet(db, cls, role)
        set = B.sets[sets[pick] or sets[1] or 0]
        if not set then mode = "lv" end
    end
    local mine = ActiveMine()
    if mine then mode = "mine" end
    local usedUnique = {}
    local mhTwo = false
    for ri, r in ipairs(ROWS) do
        local row = { r = r, inv = r.inv, idx = ri }
        local maxLv = 60
        local hand = r.type == 13 and (r.inv == 16 and "main" or "off") or nil
        local cands = Candidates(r.type, maxLv, cls, cid, fac, hand)
        if mode == "mine" then
            local l = mine.s[ri] or {}
            row.target = l[1]
            row.mineAlts = {}
            for k = 2, #l do row.mineAlts[#row.mineAlts + 1] = l[k] end
            row.mine = true
            if r.inv == 17 and not row.target and mhTwo then row.twohand = true end
        elseif mode == "set" then
            row.target = set[6][ri]
            row.sfx = set[7] and set[7][ri] or nil
            if r.inv == 17 and not row.target and mhTwo then row.twohand = true end
        else
            for _, c in ipairs(cands) do
                if not usedUnique[c.id] then row.target = c.id; break end
            end
            if r.inv == 17 and mhTwo then row.target = nil; row.twohand = true end
        end
        -- 내가 고정한 목표가 있으면 그게 이 칸의 목표
        local pin = mode ~= "mine" and db.pins and db.pins[ri]
        if pin and It(pin) then row.orig = row.target; row.target = pin; row.sfx = nil; row.pinned = true; row.twohand = nil end
        if row.target then
            usedUnique[row.target] = true
            local t = It(row.target)
            if r.inv == 16 and t and t[4] == 4 then mhTwo = true end
        end
        -- 대신 낄 것 2개
        row.alts = {}
        if row.pinned and row.orig and row.orig ~= row.target then row.alts[1] = row.orig end
        for _, a in ipairs(row.mineAlts or {}) do row.alts[#row.alts + 1] = a end
        for _, c in ipairs(cands) do
            if #row.alts >= 6 then break end
            if c.id ~= row.target and c.id ~= row.orig and not usedUnique[c.id] and not (function() for _, a in ipairs(row.alts) do if a == c.id then return true end end end)() then row.alts[#row.alts + 1] = c.id end
        end
        -- 상태
        local eq = EqID(r.inv)
        local pair = (r.type == 11 or r.type == 12) and EqID(r.inv == 11 and 12 or r.inv == 12 and 11 or r.inv == 13 and 14 or 13)
        if AS then
            -- 다른 직업 보기: 낀 것 · 가방 · 레벨 막힘은 안 따져요
            row.status = row.target and "no" or (row.twohand and "on" or nil)
        elseif row.target then
            if eq == row.target or pair == row.target then row.status = "on"
            elseif mode == "lv" then
                local g = Gain(row.target, r.inv)
                if g and g <= 0.5 then row.status = "on"; row.already = true
                elseif InBags(row.target) then row.status = "bag" else row.status = "no" end
            elseif InBags(row.target) then row.status = "bag" else row.status = "no" end
            row.blocked = Blocked(row.target, cls, lv)
        elseif row.twohand then row.status = "on" end
        rows[#rows + 1] = row
    end
    return rows, set, sets, mode
end

----------------------------------------------------------------------
-- 지도 표시 (Questie 위치 → 내 길잡이 표시)
----------------------------------------------------------------------
local function MarkNpc(npc)
    local q, z = Questie()
    if not (q and z and C_Map and C_Map.SetUserWaypoint and UiMapPoint) then return false end
    local ok, spawns = pcall(q.QueryNPCSingle, npc, "spawns")
    if not ok or type(spawns) ~= "table" then return false end
    for area, pts in pairs(spawns) do
        local okU, ui = pcall(z.GetUiMapIdByAreaId, z, area)
        local p = type(pts) == "table" and pts[1]
        if okU and ui and p and p[1] and p[1] >= 0 then
            C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(ui, p[1] / 100, p[2] / 100))
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
            if F then F:Hide() end
            if OpenWorldMap then OpenWorldMap(ui) end
            return true
        end
    end
    return false
end
local function MarkSource(s)
    if not s then return false end
    if s[1] == "v" or (s[1] == "d" and s[2] > 0 and s[4] == "") then return MarkNpc(s[2]) end
    if s[1] == "q" then
        local q = Questie()
        if q and q.QueryQuestSingle then
            local ok, sb = pcall(q.QueryQuestSingle, s[2], "startedBy")
            local npc = ok and type(sb) == "table" and type(sb[1]) == "table" and sb[1][1]
            if npc then return MarkNpc(npc) end
        end
    end
    return false
end
local function ShowRoute(s)
    if s and s[1] == "d" and s[4] ~= "" and _G.LeelMap_DungeonPreview then
        if F then F:Hide() end
        _G.LeelMap_DungeonPreview(s[4], s[5] > 0 and s[5] or nil)
        return true
    end
end

----------------------------------------------------------------------
-- 화면
----------------------------------------------------------------------
local F
local W, H, LW = 960, 610, 420
local ROWH = 50

local function Bg(f, r)
    local rim = ns.RoundRect(f, r or 14, C.acc, "BACKGROUND", 0, 0); rim:SetColor(C.acc, 0.5)
    local bg = ns.RoundRect(f, (r or 14) - 1, { 0.094, 0.063, 0.067 }, "BACKGROUND", 1, 1); bg:SetColor({ 0.094, 0.063, 0.067 }, 0.97)
    return { rim, bg }
end
local function Pill(parent, h, onClick)
    local b = CreateFrame("Button", nil, parent); b:SetHeight(h or 24)
    b.bg = ns.RoundRect(b, (h or 24) / 2, { 1, 1, 1 }, "BACKGROUND", 0, 0); b.bg:SetColor({ 1, 1, 1 }, 0.06)
    b.fs = ns.Font(b, 12, C.tx); b.fs:SetShadowColor(0, 0, 0, 0); b.fs:SetPoint("CENTER")
    function b:Set(text, on, color)
        self.fs:SetText(text)
        self:SetWidth(math.max(40, (self.fs:GetStringWidth() or 30) + 24))
        if on then self.bg:SetColor(color or C.acc, 1); self.fs:SetTextColor(0.11, 0.08, 0.09)
        else self.bg:SetColor({ 1, 1, 1 }, 0.06); self.fs:SetTextColor(C.tx[1], C.tx[2], C.tx[3]) end
    end
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end
local function Chip(parent)
    local c = CreateFrame("Frame", nil, parent); c:SetHeight(17)
    c.bg = ns.RoundRect(c, 8.5, { 1, 1, 1 }, "BACKGROUND", 2, 0)
    c.fs = ns.Font(c, 10.5, C.tx); c.fs:SetShadowColor(0, 0, 0, 0); c.fs:SetPoint("CENTER", 0, 0)
    c.star = c:CreateTexture(nil, "ARTWORK"); c.star:SetTexture(ns.MEDIA .. "ic_star"); c.star:SetSize(12, 12); c.star:SetPoint("LEFT", 0, 0); c.star:Hide()
    -- 바탕 없이 글자만 (앞에 ★)
    function c:Plain(text, col, star)
        self.fs:SetText(text); self.fs:SetTextColor(col[1], col[2], col[3]); self.bg:SetColor(col, 0)
        self.fs:ClearAllPoints(); self.fs:SetPoint("RIGHT", 0, 0)
        self.star:SetShown(star and true or false); self.star:SetVertexColor(col[1], col[2], col[3], 1)
        self:SetWidth((self.fs:GetStringWidth() or 20) + (star and 16 or 0)); self:Show()
    end
    function c:Set(text, col, solid)
        self.star:Hide(); self.fs:ClearAllPoints(); self.fs:SetPoint("CENTER", 0, 0)
        self.fs:SetText(text); self:SetWidth((self.fs:GetStringWidth() or 20) + 14)
        if solid then self.bg:SetColor(col, 1); self.fs:SetTextColor(0.11, 0.08, 0.09)
        else self.bg:SetColor(col, 0.2); self.fs:SetTextColor(col[1], col[2], col[3]) end
        self:Show()
    end
    return c
end
-- 얇은 둥근 테두리 (바탕 없이 선만)
local function Outline(parent, r)
    local o = { tex = {} }
    local function add(t) o.tex[#o.tex + 1] = t; return t end
    local q = { TOPLEFT = { 0, 0.5, 0, 0.5 }, TOPRIGHT = { 0.5, 1, 0, 0.5 }, BOTTOMLEFT = { 0, 0.5, 0.5, 1 }, BOTTOMRIGHT = { 0.5, 1, 0.5, 1 } }
    for pt, tc in pairs(q) do
        local t = add(parent:CreateTexture(nil, "BORDER")); t:SetTexture(ns.MEDIA .. "ring_thin"); t:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
        t:SetSize(r, r); t:SetPoint(pt, parent, pt, 0, 0)
    end
    local lw = math.max(1, r * 0.094)
    local function edge(a1, x1, y1, a2, x2, y2, w, h)
        local t = add(parent:CreateTexture(nil, "BORDER")); t:SetTexture(ns.WHITE)
        t:SetPoint(a1, parent, a1, x1, y1); t:SetPoint(a2, parent, a2, x2, y2)
        if w then t:SetWidth(w) else t:SetHeight(h) end
    end
    edge("TOPLEFT", r, 0, "TOPRIGHT", -r, 0, nil, lw)
    edge("BOTTOMLEFT", r, 0, "BOTTOMRIGHT", -r, 0, nil, lw)
    edge("TOPLEFT", 0, -r, "BOTTOMLEFT", 0, r, lw, nil)
    edge("TOPRIGHT", 0, -r, "BOTTOMRIGHT", 0, r, lw, nil)
    function o:SetColor(c, a) for _, t in ipairs(self.tex) do t:SetVertexColor(c[1], c[2], c[3], a or 1) end end
    return o
end
-- 테두리 단추: 앞에 작은 아이콘 · main = 분홍 테두리
local function OBtn(parent, h)
    local b = CreateFrame("Button", nil, parent); b:SetHeight(h or 28)
    b.ol = Outline(b, (h or 28) / 2)
    b.hl = ns.RoundRect(b, (h or 28) / 2, { 1, 1, 1 }, "BACKGROUND", 0, 0); b.hl:SetColor({ 1, 1, 1 }, 0)
    b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(13, 13); b.ic:SetPoint("LEFT", 12, 0)
    b.fs = ns.Font(b, 12, C.tx); b.fs:SetShadowColor(0, 0, 0, 0)
    function b:Set(text, main, icon)
        text = text:gsub("%s*★$", "")
        if not icon then
            local t = text:lower()
            if t:find("지도") or t:find("map") then icon = "pin" elseif t:find("경로") or t:find("route") then icon = "hb_map"
            elseif t:find("풀기") or t:find("unpin") then icon = "ic_star" elseif t:find("고정") or t:find("pin") then icon = "li_star" end
        end
        self.fs:SetText(text); self.fs:ClearAllPoints()
        if icon then self.ic:SetTexture(ns.MEDIA .. icon); self.ic:Show(); self.fs:SetPoint("LEFT", 30, 0)
        else self.ic:Hide(); self.fs:SetPoint("LEFT", 14, 0) end
        self:SetWidth((self.fs:GetStringWidth() or 40) + (icon and 44 or 28))
        local col = main and C.acc or { 1, 1, 1 }
        self.ol:SetColor(col, main and 0.75 or 0.2)
        self.fs:SetTextColor(main and C.acc[1] or C.tx[1], main and C.acc[2] or C.tx[2], main and C.acc[3] or C.tx[3])
        local ic = main and C.acc or (icon == "ic_star" and GOLD) or DIM
        self.ic:SetVertexColor(ic[1], ic[2], ic[3], 1)
        self.main = main
    end
    b:SetScript("OnEnter", function(self) self.hl:SetColor(self.main and C.acc or { 1, 1, 1 }, 0.08) end)
    b:SetScript("OnLeave", function(self) self.hl:SetColor({ 1, 1, 1 }, 0) end)
    return b
end
-- 밑줄 탭: 바탕 없이 글자 · 지금 탭에 분홍 밑줄
local function UTab(parent, onClick)
    local b = CreateFrame("Button", nil, parent); b:SetHeight(26)
    b.fs = ns.Font(b, 12.5, C.tx); b.fs:SetPoint("CENTER", 0, 1)
    b.ul = b:CreateTexture(nil, "ARTWORK"); b.ul:SetTexture(ns.WHITE); b.ul:SetHeight(2.5); b.ul:SetPoint("BOTTOM", 0, -1)
    b.ul:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 1)
    function b:Set(text, on)
        self.fs:SetText(text)
        local w = self.fs:GetStringWidth() or 30
        self:SetWidth(w + 18); self.ul:SetWidth(w + 2); self.ul:SetShown(on and true or false)
        local c = on and C.tx or DIM
        self.fs:SetTextColor(c[1], c[2], c[3])
        self.on = on
    end
    b:SetScript("OnEnter", function(self) if not self.on then self.fs:SetTextColor(C.tx[1], C.tx[2], C.tx[3]) end end)
    b:SetScript("OnLeave", function(self) if not self.on then self.fs:SetTextColor(DIM[1], DIM[2], DIM[3]) end end)
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end
-- 세트 이름: 제목처럼 큰 글자 + 화살표 · 아래 작은 설명
local function TextTab(parent, onClick)
    local b = CreateFrame("Button", nil, parent); b:SetHeight(34)
    b.fs = ns.Font(b, 13.5, C.tx); b.fs:SetPoint("TOPLEFT", 0, -2)
    b.ar = b:CreateTexture(nil, "ARTWORK"); b.ar:SetTexture(ns.MEDIA .. "hb_down"); b.ar:SetSize(11, 11); b.ar:SetPoint("LEFT", b.fs, "RIGHT", 5, -1)
    b.sub = ns.Font(b, 10, DIM); b.sub:SetPoint("TOPLEFT", 0, -20)
    function b:Set(text, sub, col, chev)
        col = col or C.tx
        self.fs:SetText(text); self.fs:SetTextColor(col[1], col[2], col[3])
        self.sub:SetText(sub or "")
        self.ar:SetShown(chev and true or false)
        local ac = col == C.tx and C.acc or col
        self.ar:SetVertexColor(ac[1], ac[2], ac[3], 1)
        self:SetWidth(math.max((self.fs:GetStringWidth() or 60) + (chev and 18 or 0), self.sub:GetStringWidth() or 0))
    end
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end
local function QColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return { c.r, c.g, c.b } end
    return C.tx
end
local pending = {}
local function ItemName(id)
    local n, _, q = GetItemInfo(id)
    if not n then
        pending[id] = true
        if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        local t = It(id)
        return "…", t and t[8] or 1
    end
    return n, q
end
local function ItemIcon(id)
    local _, _, _, _, icon = GetItemInfoInstant(id)
    return icon or 134400
end
local function Icon(parent, size)
    local f = CreateFrame("Button", nil, parent); f:SetSize(size, size)
    f.t = f:CreateTexture(nil, "ARTWORK"); f.t:SetPoint("TOPLEFT", 1.5, -1.5); f.t:SetPoint("BOTTOMRIGHT", -1.5, 1.5); f.t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.edge = f:CreateTexture(nil, "BACKGROUND"); f.edge:SetAllPoints(); f.edge:SetColorTexture(1, 1, 1, 1)
    f:SetScript("OnEnter", function(self) if self.id then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(self.id); GameTooltip:Show() end end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- 시안 Q2: 지금 낀 템 = 아이콘 오른쪽 아래 초록 체크 동그라미
    f.okR = f:CreateTexture(nil, "OVERLAY", nil, 1); f.okR:SetTexture(ns.MEDIA .. "circle"); f.okR:SetSize(17, 17); f.okR:SetPoint("CENTER", f, "BOTTOMRIGHT", -1, 1)
    f.okR:SetVertexColor(0.11, 0.08, 0.09, 1)
    f.okB = f:CreateTexture(nil, "OVERLAY", nil, 2); f.okB:SetTexture(ns.MEDIA .. "circle"); f.okB:SetSize(13, 13); f.okB:SetPoint("CENTER", f.okR, "CENTER")
    f.okB:SetVertexColor(GREEN[1], GREEN[2], GREEN[3], 1)
    f.okC = f:CreateTexture(nil, "OVERLAY", nil, 3); f.okC:SetTexture(ns.MEDIA .. "mv_check"); f.okC:SetSize(9, 9); f.okC:SetPoint("CENTER", f.okR, "CENTER")
    f.okC:SetVertexColor(0.11, 0.08, 0.09, 1)
    function f:Done(on) self.okR:SetShown(on); self.okB:SetShown(on); self.okC:SetShown(on) end
    f:Done(false)
    function f:Set(id)
        self.id = id
        self:Done(false)
        self.t:SetTexture(ItemIcon(id))
        local t = It(id)
        local qc = QColor(t and t[8] or 1)
        self.edge:SetColorTexture(qc[1], qc[2], qc[3], 1)
        self:Show()
    end
    return f
end
local function Status(parent)
    local s = parent:CreateTexture(nil, "ARTWORK"); s:SetSize(16, 16)
    function s:SetState(st)
        if st == "on" then self:SetTexture("Interface\\RAIDFRAME\\ReadyCheck-Ready"); self:SetVertexColor(1, 1, 1, 1)
        elseif st == "bag" then self:SetTexture(ns.MEDIA .. "circle"); self:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
        else self:SetTexture(ns.MEDIA .. "circle"); self:SetVertexColor(1, 1, 1, 0.16) end
    end
    return s
end

local function Paint() end
local Refresh
local FindMenu
local XDialog, ChatShare

-- 왼쪽 한 줄
local function MakeRow(p)
    local b = CreateFrame("Button", nil, p); b:SetHeight(ROWH - 6)
    b.bg = ns.RoundRect(b, 9, { 1, 1, 1 }, "BACKGROUND", 0, 0)
    b.st = Status(b); b.st:SetPoint("LEFT", 10, 0)
    b.slot = ns.Font(b, 11, DIM); b.slot:SetPoint("LEFT", 32, 0); b.slot:SetWidth(40); b.slot:SetJustifyH("LEFT")
    b.icon = Icon(b, 32); b.icon:SetPoint("LEFT", 74, 0)
    b.name = ns.Font(b, 13); b.name:SetPoint("TOPLEFT", 114, -6); b.name:SetJustifyH("LEFT"); b.name:SetWordWrap(false)
    b.chip = Chip(b); b.chip:SetPoint("TOPLEFT", 114, -24)
    b.sub = ns.Font(b, 10.5, DIM); b.sub:SetPoint("LEFT", b.chip, "RIGHT", 6, 0); b.sub:SetJustifyH("LEFT"); b.sub:SetWordWrap(false)
    b.badge = Chip(b); b.badge:SetPoint("RIGHT", -24, 0)
    b.gain = ns.Font(b, 12, GREEN); b.gain:SetPoint("RIGHT", -24, 0)
    b.arrow = ns.Font(b, 15, DIM); b.arrow:SetPoint("RIGHT", -8, 0); b.arrow:SetText("›")
    -- 시안 CB 줄: 바탕 없이 · 고른 줄만 왼쪽 분홍 막대 · 오른쪽 끝 "입어 보기" 동그라미
    -- 줄 왼쪽 둥근 모서리를 따라 휘는 분홍 테 (위 · 아래 모서리 = 고리 그림 1/4 · 가운데 = 직선)
    local bar = { tex = {} }
    local function bt(t) bar.tex[#bar.tex + 1] = t; t:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 1); t:Hide(); return t end
    local tl = bt(b:CreateTexture(nil, "ARTWORK")); tl:SetTexture(ns.MEDIA .. "ring"); tl:SetTexCoord(0, 0.5, 0, 0.5); tl:SetSize(9, 9); tl:SetPoint("TOPLEFT", 0, 0)
    local bl = bt(b:CreateTexture(nil, "ARTWORK")); bl:SetTexture(ns.MEDIA .. "ring"); bl:SetTexCoord(0, 0.5, 0.5, 1); bl:SetSize(9, 9); bl:SetPoint("BOTTOMLEFT", 0, 0)
    local md = bt(b:CreateTexture(nil, "ARTWORK")); md:SetTexture(ns.WHITE); md:SetWidth(2); md:SetPoint("TOPLEFT", 0, -9); md:SetPoint("BOTTOMLEFT", 0, 9)
    function bar:Show() for _, t in ipairs(self.tex) do t:Show() end end
    function bar:Hide() for _, t in ipairs(self.tex) do t:Hide() end end
    function bar:SetShown(on) if on then self:Show() else self:Hide() end end
    b.bar = bar
    b.tryB = CreateFrame("Button", nil, b); b.tryB:SetSize(24, 24); b.tryB:SetPoint("RIGHT", -8, 0)
    b.tryB.bg = b.tryB:CreateTexture(nil, "BACKGROUND"); b.tryB.bg:SetTexture(ns.MEDIA .. "circle"); b.tryB.bg:SetAllPoints()
    b.tryB.ic = b.tryB:CreateTexture(nil, "ARTWORK"); b.tryB.ic:SetTexture(ns.MEDIA .. "eye"); b.tryB.ic:SetSize(14, 14); b.tryB.ic:SetPoint("CENTER")
    b.tryB:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(L("캐릭터에 입어 보기")); GameTooltip:Show() end)
    b.tryB:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b.tryB:Hide()
    -- 찾기 줄: [★ 1순위] [+ 대체] · 칸별 줄: 대체 아이콘
    b.rk1 = Pill(b, 20); b.rk2 = Pill(b, 20)
    b.rk1:Hide(); b.rk2:Hide()
    b.tag = Chip(b); b.tag:Hide()
    -- 던전 줄: 뒤에 로딩 그림 (오른쪽에서 왼쪽으로 흐려져요)
    b.art = b:CreateTexture(nil, "BACKGROUND", nil, 2); b.art:Hide()
    -- 던전 줄: 왼쪽 입장권 조각 (시안 J) · LV / 시작 레벨 / ~끝 레벨 · 오른쪽 점선
    local st = CreateFrame("Frame", nil, b); st:SetWidth(44); st:SetPoint("TOPLEFT", 3, -3); st:SetPoint("BOTTOMLEFT", 3, 3); st:Hide()
    st.bg = ns.RoundRect(st, 8, GREEN, "BACKGROUND", 0, 0)
    st.sq = st:CreateTexture(nil, "BACKGROUND", nil, 1); st.sq:SetTexture(ns.WHITE); st.sq:SetPoint("TOPRIGHT"); st.sq:SetPoint("BOTTOMRIGHT"); st.sq:SetWidth(10)
    local ink = { 0.20, 0.07, 0.10 }
    -- 줄 높이(약 38)에 맞춰 세 줄이 겹치지 않게: LV 7 · 숫자 15 · ~끝 8.5
    -- 시안 32 · 대각선: 왼쪽 위 시작 레벨 · 사선 · 오른쪽 아래 끝 레벨
    st.lo = ns.Font(st, 14, ink); st.lo:SetShadowColor(0, 0, 0, 0); st.lo:SetPoint("TOPLEFT", 5, -4)
    st.hi = ns.Font(st, 10.5, ink); st.hi:SetShadowColor(0, 0, 0, 0); st.hi:SetPoint("BOTTOMRIGHT", -7, 4); st.hi:SetAlpha(0.8)
    st.sl = st:CreateTexture(nil, "ARTWORK"); st.sl:SetTexture(ns.WHITE); st.sl:SetSize(26, 1.5); st.sl:SetPoint("CENTER", -2, 0)
    st.sl:SetVertexColor(ink[1], ink[2], ink[3], 0.4)
    if st.sl.SetRotation then st.sl:SetRotation(math.rad(40)) end
    -- 점선 + 위아래 반달 홈 (입장권 떼는 자리)
    st.dash = {}
    for k = 1, 9 do
        local d = st:CreateTexture(nil, "OVERLAY"); d:SetTexture(ns.WHITE); d:SetSize(1.5, 3.5); d:SetVertexColor(0.20, 0.07, 0.10, 0.55)
        d:SetPoint("TOPRIGHT", st, "TOPRIGHT", -0.5, -6 - (k - 1) * 6); d:Hide(); st.dash[k] = d
    end
    st.n1 = st:CreateTexture(nil, "OVERLAY", nil, 2); st.n1:SetTexture(ns.MEDIA .. "circle"); st.n1:SetSize(6, 6); st.n1:SetPoint("CENTER", st, "TOPRIGHT", 0, 0)
    st.n2 = st:CreateTexture(nil, "OVERLAY", nil, 2); st.n2:SetTexture(ns.MEDIA .. "circle"); st.n2:SetSize(6, 6); st.n2:SetPoint("CENTER", st, "BOTTOMRIGHT", 0, 0)
    st.n1:SetVertexColor(0.11, 0.075, 0.08, 1); st.n2:SetVertexColor(0.11, 0.075, 0.08, 1)
    function st:Set(lo, hi, col, plv)
        self.bg:SetColor(col, 0.95); self.sq:SetVertexColor(col[1], col[2], col[3], 0.95)
        self.lo:SetText(lo); self.hi:SetText(hi)
        local ph = self:GetParent():GetHeight() or 50; if ph < 10 then ph = 50 end
        local n = math.floor((ph - 6 - 12) / 6)
        for k, d in ipairs(self.dash) do d:SetShown(k <= n) end
        self:Show()
    end
    function st:Off() self:Hide(); for _, d in ipairs(self.dash) do d:Hide() end end
    b.stub = st
    b.art:SetPoint("TOPRIGHT", -1, -1); b.art:SetPoint("BOTTOMRIGHT", -1, 1)
    b.altL = ns.Font(b, 9.5, DIM); b.altL:SetText(L("대체")); b.altL:Hide()
    b.altI = {}
    for k = 1, 3 do
        local t = b:CreateTexture(nil, "ARTWORK"); t:SetSize(18, 18); t:Hide()
        if k == 1 then t:SetPoint("RIGHT", b, "RIGHT", -96, 0) else t:SetPoint("RIGHT", b.altI[k - 1], "LEFT", -3, 0) end
        b.altI[k] = t
    end
    b.altL:SetPoint("RIGHT", b.altI[1], "LEFT", -4, 0)
    function b:Slim(on, h)
        self:SetHeight(h)
        self.st:SetShown(not on); self.arrow:SetShown(not on); self.bar:Hide(); self.tryB:SetShown(on and true or false)
        self.slot:ClearAllPoints(); self.icon:ClearAllPoints(); self.name:ClearAllPoints(); self.gain:ClearAllPoints(); self.badge:ClearAllPoints()
        if on then
            self.slot:SetPoint("LEFT", 12, 0); self.slot:SetWidth(36)
            self.icon:SetSize(28, 28); self.icon:SetPoint("LEFT", 50, 0)
            self.name:SetPoint("TOPLEFT", 88, -4)
            self.gain:SetPoint("RIGHT", -42, 0); self.badge:SetPoint("RIGHT", -42, 0)
        else
            self.slot:SetPoint("LEFT", 32, 0); self.slot:SetWidth(40)
            self.icon:SetSize(32, 32); self.icon:SetPoint("LEFT", 74, 0)
            self.name:SetPoint("TOPLEFT", 114, -6)
            self.gain:SetPoint("RIGHT", -24, 0); self.badge:SetPoint("RIGHT", -24, 0)
        end
        self.slim = on
    end
    b:SetScript("OnClick", function(self) if self.onClick then self.onClick(self) end end)
    return b
end

-- 내 캐릭터 모델: 창 왼쪽에 붙는 판 · 고른 BiS 를 입어 봐요 (와우 기본 입어 보기와 같은 방식)
local MW = 380
local function ItemString(id, sfx) return "item:" .. id .. ":0:0:0:0:0:" .. (sfx or 0) end
local function BuildModel()
    -- 시안 CB: 창 안 왼쪽 판 (머리줄 아래 · 목록 왼쪽) · 칸별 보기에서만
    local M = CreateFrame("Frame", nil, F)
    M:SetPoint("TOPLEFT", 14, -62); M:SetPoint("BOTTOMLEFT", 14, 16); M:SetWidth(MW)
    M.bg = ns.RoundRect(M, 14, { 1, 1, 1 }, "BACKGROUND", 0, 0); M.bg:SetColor({ 1, 1, 1 }, 0.03)
    local glow = M:CreateTexture(nil, "BORDER"); glow:SetTexture(ns.MEDIA .. "soft_glow"); glow:SetSize(420, 420); glow:SetPoint("CENTER", 0, 40)
    glow:SetVertexColor(0.71, 0.36, 0.94, 0.28)
    local glow2 = M:CreateTexture(nil, "BORDER"); glow2:SetTexture(ns.MEDIA .. "soft_glow"); glow2:SetSize(240, 44); glow2:SetPoint("BOTTOM", 0, 92)
    glow2:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.35)
    M.name = ns.Font(M, 13.5); M.name:SetPoint("TOPLEFT", 16, -14)
    M.sub = ns.Font(M, 10.5, DIM); M.sub:SetPoint("TOPLEFT", 16, -32)
    -- 보기 방식: 지금 · 입어 보기 · BiS 전부 (판 오른쪽 위 · 어두운 트랙)
    -- 캐릭터 ↔ 자세히: 오른쪽 위 작은 아이콘 두 개 (👤 / 📄)
    local tg = CreateFrame("Frame", nil, M); tg:SetSize(58, 28); tg:SetPoint("TOPRIGHT", -12, -12)
    tg.bg = ns.RoundRect(tg, 10, { 0, 0, 0 }, "BACKGROUND", 0, 0); tg.bg:SetColor({ 0, 0, 0 }, 0.35)
    M.tabs = {}
    for i, k in ipairs({ "char", "det" }) do
        local b = CreateFrame("Button", nil, tg); b:SetSize(26, 22); b:SetPoint("LEFT", 3 + (i - 1) * 26, 0)
        b.bg = ns.RoundRect(b, 7, C.acc, "BACKGROUND", 1, 0)
        b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetTexture(ns.MEDIA .. (k == "char" and "li_user" or "li_doc")); b.ic:SetSize(15, 15); b.ic:SetPoint("CENTER")
        b.key = k
        b:SetScript("OnClick", function() DB().mpane = k; Refresh() end)
        b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(k == "char" and L("캐릭터 · 입어 보기") or L("자세히 · 얻는 법 · 대신할 템")); GameTooltip:Show() end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        M.tabs[i] = b
    end
    function M:Tabs(mode)
        for _, b in ipairs(self.tabs) do
            local on = b.key == mode
            b.bg:SetColor(C.acc, on and 0.25 or 0)
            local c = on and C.acc or DIM
            b.ic:SetVertexColor(c[1], c[2], c[3], 1)
        end
    end
    local track = CreateFrame("Frame", nil, M); track:SetHeight(28); track:SetPoint("TOPRIGHT", tg, "TOPLEFT", -6, 0)
    track.bg = ns.RoundRect(track, 14, { 0, 0, 0 }, "BACKGROUND", 0, 0); track.bg:SetColor({ 0, 0, 0 }, 0.35)
    M.modes = {}
    local prev, tw = nil, 6
    for i, mo in ipairs({ { "now", "지금" }, { "try", "입어 보기" }, { "all", "BiS 전부" } }) do
        local b = Pill(track, 22, function() DB().look = mo[1]; M:Update() end)
        b.key, b.label = mo[1], L(mo[2])
        b:Set(b.label, false)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 2, 0) else b:SetPoint("LEFT", 3, 0) end
        prev = b; M.modes[i] = b; tw = tw + b:GetWidth() + 2
    end
    track:SetWidth(tw)
    M.track = track
    local m = CreateFrame("DressUpModel", nil, M)
    m:SetPoint("TOPLEFT", 6, -52); m:SetPoint("BOTTOMRIGHT", -6, 92)
    M.m = m
    M.facing, M.zoom = 0, 0
    local function Cam()
        if m.SetCamDistanceScale then pcall(m.SetCamDistanceScale, m, 1.05 - M.zoom * 0.28)
        else pcall(m.SetPosition, m, M.zoom - 0.2, 0, -0.12) end
    end
    M.Cam = Cam
    -- 끌어서 돌리기 · 휠로 당기기
    m:EnableMouse(true); m:EnableMouseWheel(true)
    m:SetScript("OnMouseDown", function(self, btn) if btn == "LeftButton" then self.dragX = GetCursorPosition() end end)
    m:SetScript("OnMouseUp", function(self) self.dragX = nil end)
    m:SetScript("OnUpdate", function(self)
        if not self.dragX then return end
        local cx = GetCursorPosition()
        M.facing = M.facing + (cx - self.dragX) * 0.012; self.dragX = cx
        pcall(self.SetFacing, self, M.facing)
    end)
    m:SetScript("OnMouseWheel", function(self, d)
        M.zoom = math.max(0, math.min(2.2, M.zoom + d * 0.25)); Cam()
    end)
    -- 아래: 지금 입어 보는 템 (어두운 띠)
    local cap = CreateFrame("Frame", nil, M); cap:SetPoint("BOTTOMLEFT", 12, 50); cap:SetPoint("BOTTOMRIGHT", -12, 50); cap:SetHeight(40)
    cap.bg = ns.RoundRect(cap, 10, { 0, 0, 0 }, "BACKGROUND", 0, 0); cap.bg:SetColor({ 0, 0, 0 }, 0.35)
    cap.icon = Icon(cap, 26); cap.icon:SetPoint("LEFT", 8, 0)
    cap.t = ns.Font(cap, 11.5); cap.t:SetJustifyH("LEFT"); cap.t:SetWordWrap(false); cap.t:SetWidth(MW - 150)
    cap.s = ns.Font(cap, 10, DIM); cap.s:SetJustifyH("LEFT"); cap.s:SetWordWrap(false); cap.s:SetWidth(MW - 150)
    cap.reset = OBtn(cap, 24); cap.reset:SetPoint("RIGHT", -8, 0); cap.reset:Set(L("원래대로"), false, false)
    cap.reset:SetScript("OnClick", function() DB().look = "now"; M:Update() end)
    M.cap = cap
    local function CapText(hasIcon)
        local x0 = hasIcon and 42 or 12
        cap.t:ClearAllPoints(); cap.t:SetPoint("TOPLEFT", x0, -6)
        cap.s:ClearAllPoints(); cap.s:SetPoint("TOPLEFT", x0, -22)
    end
    -- 돌리기 단추 · 접기
    local function RotBtn(flip, dx, anchor)
        local b = Pill(M, 26, function() M.facing = M.facing + dx; pcall(m.SetFacing, m, M.facing) end)
        b:Set("", false); b:SetWidth(30)
        b.ar = b:CreateTexture(nil, "ARTWORK"); b.ar:SetTexture(ns.MEDIA .. "roll_chev"); b.ar:SetSize(11, 11); b.ar:SetPoint("CENTER")
        if flip then b.ar:SetTexCoord(1, 0, 0, 1) end
        b.ar:SetVertexColor(DIM[1], DIM[2], DIM[3], 1)
        b:SetPoint(unpack(anchor))
        return b
    end
    local r1 = RotBtn(true, -0.5, { "BOTTOMLEFT", 12, 12 })
    local r2 = RotBtn(false, 0.5, { "LEFT", r1, "RIGHT", 4, 0 })
    M.charOnly = { m, cap, r1, r2, track, glow, glow2 }
    M.hint = ns.Font(M, 10, DIM); M.hint:SetPoint("LEFT", r2, "RIGHT", 10, 0); M.hint:SetText(L("끌어서 돌리기 · 휠로 당기기"))
    M.charOnly[#M.charOnly + 1] = M.hint
    local function Dress()
        m:SetUnit("player"); pcall(m.SetFacing, m, M.facing); Cam()
    end
    local pending = false
    local function TryOn(id, sfx)
        if not id then return end
        if not (C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)) and not pending then
            pending = true
            C_Timer.After(0.4, function() pending = false; if M:IsShown() then M:Update() end end)
        end
        pcall(m.TryOn, m, ItemString(id, sfx))
    end
    function M:Update()
        if not self:IsShown() then return end
        local mode = DB().look or "try"
        for _, b in ipairs(self.modes) do b:Set(b.label, b.key == mode) end
        self.name:SetText(UnitName("player") or "")
        self.sub:SetText((L("%d레벨")):format(UnitLevel("player") or 60) .. " · " .. (UnitClass("player") or "") .. (AS and ("  |cfff4c66a" .. L("다른 직업 템 입혀 보기") .. "|r") or ""))
        Dress()
        local row = F.lookRow
        if mode == "all" then
            pcall(m.Undress, m)
            local n = 0
            for _, r in ipairs(F.rowsData or {}) do if r.target then TryOn(r.target, r.sfx); n = n + 1 end end
            cap.icon:Hide(); CapText(false)
            cap.t:SetText(L("BiS 다 입은 모습")); cap.t:SetTextColor(C.acc[1], C.acc[2], C.acc[3])
            cap.s:SetText((L("%d칸 · 세트 그대로")):format(n)); cap.reset:Show()
        elseif mode == "try" and row and row.target then
            TryOn(row.target, row.sfx)
            local n, q = ItemName(row.target); local qc = QColor(q)
            cap.icon:Set(row.target); CapText(true)
            cap.t:SetText((L("%s 입어 보는 중")):format(n)); cap.t:SetTextColor(qc[1], qc[2], qc[3])
            cap.s:SetText((L("%s만 바꿨어요 · 나머지는 지금 장비")):format(L(row.r.name))); cap.reset:Show()
        else
            cap.icon:Hide(); CapText(false)
            cap.t:SetText(L("지금 내 모습")); cap.t:SetTextColor(C.tx[1], C.tx[2], C.tx[3])
            cap.s:SetText(mode == "try" and L("목록에서 템을 고르면 입어 봐요") or L("지금 낀 장비 그대로")); cap.reset:Hide()
        end
    end
    M:SetScript("OnShow", function(self) self:Update() end)
    M:Hide()
    F.M = M
    -- 목록 아래 요약 띠: 고른 템 · 오름 · 지도 · 고정 (시안 CB)
    -- 시안 S2: 왼쪽 변화 배지 · 가운데 능력치 오르내림 + 얻는 곳 알약 · 오른쪽 동그라미 단추 두 개
    local sum = CreateFrame("Frame", nil, F); sum:SetHeight(54)
    sum.bg = ns.RoundRect(sum, 12, { 1, 1, 1 }, "BACKGROUND", 0, 0); sum.bg:SetColor({ 1, 1, 1 }, 0.04)
    sum.badge = CreateFrame("Frame", nil, sum); sum.badge:SetSize(74, 42); sum.badge:SetPoint("LEFT", 8, 0)
    sum.badge.bg = ns.RoundRect(sum.badge, 10, GREEN, "BACKGROUND", 1, 0)
    sum.gain = ns.Font(sum.badge, 16, GREEN); sum.gain:SetPoint("CENTER", 0, 5)
    sum.gsub = ns.Font(sum.badge, 9, DIM); sum.gsub:SetPoint("CENTER", 0, -11)
    sum.st = ns.Font(sum, 11.5, C.tx); sum.st:SetJustifyH("LEFT"); sum.st:SetWordWrap(false)
    sum.st:SetPoint("TOPLEFT", sum.badge, "TOPRIGHT", 12, -3)
    sum.c1 = Chip(sum); sum.c1:SetPoint("BOTTOMLEFT", sum.badge, "BOTTOMRIGHT", 12, 2)
    sum.c2 = Chip(sum); sum.c2:SetPoint("LEFT", sum.c1, "RIGHT", 5, 0)
    -- 동그라미 단추 (글자는 툴팁)
    local function CBtn(col)
        local b = CreateFrame("Button", nil, sum); b:SetSize(30, 30)
        b.fill = b:CreateTexture(nil, "BACKGROUND"); b.fill:SetTexture(ns.MEDIA .. "circle"); b.fill:SetAllPoints()
        b.ring = b:CreateTexture(nil, "BORDER"); b.ring:SetTexture(ns.MEDIA .. "ring_thin"); b.ring:SetAllPoints()
        b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(14, 14); b.ic:SetPoint("CENTER")
        function b:Set(text, on, icon)
            self.tip = text
            self.ic:SetTexture(ns.MEDIA .. (icon or "pin"))
            if on then
                self.fill:SetVertexColor(col[1], col[2], col[3], 1); self.ring:SetVertexColor(col[1], col[2], col[3], 1)
                self.ic:SetVertexColor(0.11, 0.08, 0.09, 1)
            else
                self.fill:SetVertexColor(col[1], col[2], col[3], 0.1); self.ring:SetVertexColor(col[1], col[2], col[3], 0.9)
                self.ic:SetVertexColor(col[1], col[2], col[3], 1)
            end
        end
        b:SetScript("OnEnter", function(self) if self.tip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tip); GameTooltip:Show() end end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return b
    end
    sum.pin = CBtn(GOLD); sum.pin:SetPoint("RIGHT", -12, 0)
    sum.map = CBtn(C.acc); sum.map:SetPoint("RIGHT", sum.pin, "LEFT", -8, 0)
    sum:Hide()
    F.sum = sum
    -- 접었을 때: 창 왼쪽 가장자리 분홍 손잡이 (칸별 보기에서)
    local tab = CreateFrame("Button", nil, F); tab:SetSize(16, 64); tab:SetPoint("RIGHT", F, "LEFT", 1, 40)
    tab.bg = ns.RoundRect(tab, 7, C.acc, "BACKGROUND", 0, 0)
    tab.ic = tab:CreateTexture(nil, "ARTWORK"); tab.ic:SetTexture(ns.MEDIA .. "roll_chev"); tab.ic:SetSize(10, 10); tab.ic:SetPoint("CENTER")
    tab.ic:SetVertexColor(0.16, 0.08, 0.09, 1)
    tab:SetScript("OnClick", function() DB().model = true; Refresh() end)
    tab:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(L("내 캐릭터 보기 · 입어 보기")); GameTooltip:Show() end)
    tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    tab:Hide()
    F.mTab = tab
end

local function Build()
    F = CreateFrame("Frame", "LeelUI_BiS", UIParent)
    F:SetSize(W, H); F:SetPoint("CENTER", 0, 30); F:SetFrameStrata("HIGH"); F:SetToplevel(true); F:SetFrameLevel(10)
    F:EnableMouse(true); F:SetMovable(true); F:RegisterForDrag("LeftButton"); F:SetClampedToScreen(true)
    F:SetScript("OnDragStart", F.StartMoving); F:SetScript("OnDragStop", F.StopMovingOrSizing)
    tinsert(UISpecialFrames, "LeelUI_BiS")
    F.bgs = Bg(F)
    -- 직업 아이콘 칩: 아이콘 + 직업 색 테 · 이름 알약 (다른 직업 보는 중엔 금빛)
    F.logo = F:CreateTexture(nil, "ARTWORK"); F.logo:SetTexture(ns.MEDIA .. "icon"); F.logo:SetSize(30, 30); F.logo:SetPoint("TOPLEFT", 14, -12)
    F.logoRing = F:CreateTexture(nil, "OVERLAY"); F.logoRing:SetTexture(ns.MEDIA .. "ring_thin"); F.logoRing:SetPoint("TOPLEFT", F.logo, "TOPLEFT", -2, 2); F.logoRing:SetPoint("BOTTOMRIGHT", F.logo, "BOTTOMRIGHT", 2, -2)
    if F.logo.SetMask then pcall(F.logo.SetMask, F.logo, ns.MEDIA .. "circle") end
    F.badge = F:CreateTexture(nil, "OVERLAY", nil, 2); F.badge:SetSize(14, 14); F.badge:SetPoint("BOTTOMRIGHT", F.logo, "BOTTOMRIGHT", 4, -4)
    F.badgeBg = F:CreateTexture(nil, "OVERLAY", nil, 1); F.badgeBg:SetTexture(ns.MEDIA .. "circle"); F.badgeBg:SetVertexColor(0.094, 0.063, 0.067, 1)
    F.badgeBg:SetPoint("TOPLEFT", F.badge, "TOPLEFT", -1.5, 1.5); F.badgeBg:SetPoint("BOTTOMRIGHT", F.badge, "BOTTOMRIGHT", 1.5, -1.5)
    F.asBar = F:CreateTexture(nil, "ARTWORK"); F.asBar:SetTexture(ns.WHITE); F.asBar:SetSize(3, 40); F.asBar:SetPoint("TOPLEFT", 6, -8); F.asBar:SetVertexColor(GOLD[1], GOLD[2], GOLD[3]); F.asBar:Hide()
    F.title = ns.Font(F, 16); F.title:SetPoint("TOPLEFT", 52, -11); F.title:SetText(L("르엘 BiS"))
    F.whoP = CreateFrame("Frame", nil, F); F.whoP:SetHeight(18); F.whoP:SetPoint("TOPLEFT", 49, -30)
    F.whoP.bg = ns.RoundRect(F.whoP, 9, { 1, 1, 1 }, "BACKGROUND", 2, 0)
    F.who = ns.Font(F.whoP, 10.5, DIM); F.who:SetShadowColor(0, 0, 0, 0); F.who:SetPoint("LEFT", 8, 0)
    F.whoP.ar = F.whoP:CreateTexture(nil, "OVERLAY"); F.whoP.ar:SetTexture(ns.MEDIA .. "hb_down"); F.whoP.ar:SetSize(11, 11); F.whoP.ar:SetPoint("RIGHT", -6, 0)
    -- 직업 바꿔 보기: 이름 줄을 누르면 모든 직업 · 역할 목록
    local wb = CreateFrame("Button", nil, F); wb:SetPoint("TOPLEFT", 12, -8); wb:SetPoint("BOTTOMRIGHT", F.whoP, "BOTTOMRIGHT", 2, -2)
    wb:SetScript("OnClick", function() if F.pick:IsShown() then F.pick:Hide() else F.pick:Show() end end)
    wb:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT"); GameTooltip:SetText(L("다른 직업 BiS 보기")); GameTooltip:AddLine(L("누르면 모든 직업 · 역할 목록이 나와요"), 1, 1, 1); GameTooltip:Show() end)
    wb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local pk = CreateFrame("Frame", nil, F); pk:SetFrameLevel(F:GetFrameLevel() + 40); pk:SetPoint("TOPLEFT", 14, -50); pk:SetSize(400, 10)
    pk:EnableMouse(true)
    Bg(pk, 12)
    pk.rows = {}
    local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
    local CID = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }
    local ROLES = { WARRIOR = { "melee", "tank" }, PALADIN = { "healer", "tank", "melee" }, HUNTER = { "ranged", "melee" }, ROGUE = { "melee" },
        PRIEST = { "healer", "caster" }, SHAMAN = { "caster", "melee", "healer" }, MAGE = { "caster" }, WARLOCK = { "caster" }, DRUID = { "caster", "melee", "tank", "healer" } }
    local function Pick(cls, role)
        AS = cls and { cls = cls, cid = CID[cls], role = role } or nil
        wipe(statCache); wipe(candCache); wipe(dropCache)
        F.sel, F.selGroup, F.selDung, F.dSkip = nil, nil, nil, 0
        pk:Hide(); Refresh()
    end
    local y = -12
    local mine = Pill(pk, 24, function() Pick(nil) end); mine:SetPoint("TOPLEFT", 12, y); mine:Set(L("내 캐릭터로 돌아가기"), true)
    pk.mine = mine
    y = y - 32
    for _, cls in ipairs(CLASSES) do
        local nm = ClassName(cls)
        local col = type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[cls]
        if col and type(col.r) ~= "number" then col = nil end
        local fs = ns.Font(pk, 12.5); fs:SetPoint("TOPLEFT", 16, y - 5); fs:SetText(nm)
        if col then fs:SetTextColor(col.r, col.g, col.b) end
        local x = 110
        for _, role in ipairs(ROLES[cls]) do
            local list = SetsFor(cls, role)
            local has = #list > 0
            local b = Pill(pk, 22, function() Pick(cls, role) end)
            b:SetPoint("TOPLEFT", x, y)
            -- 역할 단추: 앞에 특성 아이콘 · 세트 없는 역할은 흐리게
            b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(16, 16); b.ic:SetPoint("LEFT", 4, 0)
            if b.ic.SetMask then pcall(b.ic.SetMask, b.ic, ns.MEDIA .. "circle") end
            local sp = SpecIcon(cls, role, has and B.sets[list[1]][3] or nil)
            if sp then b.ic:SetTexture(sp) else b.ic:Hide() end
            b.label = L((ns.GearRoleName and ns.GearRoleName[role]) or role)
            b.has = has
            function b:SetOn(on)
                self:Set(self.label, on)
                if self.ic:IsShown() then self:SetWidth(self:GetWidth() + 12); self.fs:ClearAllPoints(); self.fs:SetPoint("CENTER", 7, 0) end
                self:SetAlpha((self.has or on) and 1 or 0.5)
            end
            b:SetOn(false)
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(ClassName(cls) .. " · " .. self.label)
                if self.has then GameTooltip:AddLine((L("WoWSims 세트 %d개")):format(#list), 1, 1, 1)
                else GameTooltip:AddLine(L("WoWSims 세트 없음 · 능력치 추천만"), 0.66, 0.57, 0.56) end
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            b.cls, b.role = cls, role
            pk.rows[#pk.rows + 1] = b
            x = x + b:GetWidth() + 5
        end
        y = y - 28
    end
    local note = ns.Font(pk, 10.5, DIM); note:SetPoint("TOPLEFT", 16, y - 4); note:SetText(L("흐린 역할 = WoWSims 세트 없음 (능력치 추천만) · 창을 닫으면 내 캐릭터로 돌아와요"))
    pk:SetHeight(-y + 26)
    pk:SetScript("OnShow", function()
        for _, b in ipairs(pk.rows) do b:SetOn(AS and AS.cls == b.cls and AS.role == b.role) end
    end)
    pk:Hide()
    F.pick = pk
    F.pickMine = function() Pick(nil) end
    local x = CreateFrame("Button", nil, F); x:SetSize(24, 24); x:SetPoint("TOPRIGHT", -10, -10)
    x.fs = ns.Font(x, 18, DIM); x.fs:SetPoint("CENTER"); x.fs:SetText("×"); x:SetScript("OnClick", function() F:Hide() end)
    -- 탭
    F.tabLv = TextTab(F)
    F.tabLv:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(L("능력치 추천"))
        GameTooltip:AddLine(L("WoWSims 세트가 없는 역할이에요. 능력치 점수로 고른 60레벨 추천이에요."), 1, 1, 1, true); GameTooltip:Show()
    end)
    F.tabLv:SetScript("OnLeave", function() GameTooltip:Hide() end); F.tabLv:SetPoint("TOPLEFT", 190, -11)
    F.tabSet = TextTab(F, function(self)
        -- 세트 메뉴: WoWSims 추천 · ★ 내 세트 · 새 세트 · 이름 바꾸기 · 지우기
        local d = DB()
        local cls = Me(); local role = MyRole()
        local sets = SetsFor(cls, role)
        local mine, mi = ActiveMine()
        local o = { { head = L("WoWSims 추천") } }
        for i, si in ipairs(sets) do
            local st = B.sets[si]
            o[#o + 1] = { i, "WoWSims · " .. L(st[3]), not mine and PickedSet(d, cls, role) == i, function() SetMine(nil); SetPickedSet(d, cls, role, i) end }
        end
        if #sets == 0 then o[#o + 1] = { 0, L("능력치 추천 (르엘 무게)"), not mine, function() SetMine(nil) end } end
        o[#o + 1] = { sep = true }
        o[#o + 1] = { head = "|cfff4c66a★|r " .. L("내 세트") }
        for i, ms in ipairs(MySets(cls)) do
            if i <= 8 then
                o[#o + 1] = { "m" .. i, "|cfff4c66a★|r " .. ms.name .. "  |cffa8928f" .. MineCount(ms) .. "/17|r", mi == i, function() SetMine(i) end }
            end
        end
        o[#o + 1] = { sep = true }
        o[#o + 1] = { "new", "|cfff2b3c2+ " .. L("새 세트 (지금 것 복사)") .. "|r", false, function() F.askName("new", F.rowsData) end }
        o[#o + 1] = { "empty", "|cfff2b3c2+ " .. L("새 빈 세트") .. "|r", false, function() F.askName("new") end }
        o[#o + 1] = { sep = true }
        o[#o + 1] = { "imp", L("가져오기 (글자 붙여넣기)"), false, function() XDialog("import") end }
        if mine then
            o[#o + 1] = { "exp", L("내보내기 · 글자로 복사"), false, function() XDialog("export") end }
            o[#o + 1] = { "chat", L("채팅에 보내기"), false, function() ChatShare() end }
            o[#o + 1] = { sep = true }
            o[#o + 1] = { "ren", L("이름 바꾸기 · ") .. mine.name, false, function() F.askName("ren") end }
            o[#o + 1] = { "del", "|cffff8a8a" .. L("이 세트 지우기") .. "|r", false, function() F.askName("del") end }
        end
        FindMenu(self, o, false)
    end)
    -- 이름 묻기 · 지우기 확인
    StaticPopupDialogs["LEELUI_BIS_SETNAME"] = {
        text = "%s", button1 = OKAY, button2 = CANCEL, hasEditBox = true, maxLetters = 24,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
        OnShow = function(self, data) local eb = self.editBox or self.EditBox; eb:SetText(data.def or ""); eb:HighlightText(); eb:SetFocus() end,
        OnAccept = function(self, data) local eb = self.editBox or self.EditBox; data.fn(eb:GetText()) end,
        EditBoxOnEnterPressed = function(self) local p = self:GetParent(); local b = p.button1 or p.Button1; if b then b:Click() end end,
        EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    }
    StaticPopupDialogs["LEELUI_BIS_SETDEL"] = {
        text = "%s", button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
        OnAccept = function(self, data) data.fn() end,
    }
    function F.askName(what, rows)
        local mine, mi = ActiveMine()
        if what == "new" then
            local n = #MySets() + 1
            StaticPopup_Show("LEELUI_BIS_SETNAME", L("새 내 세트 이름"), nil, { def = (L("내 세트 %d")):format(n), fn = function(t)
                t = (t or ""):gsub("^%s+", ""):gsub("%s+$", ""); if t == "" then t = (L("내 세트 %d")):format(n) end
                NewMine(t, rows); Refresh() end })
        elseif what == "ren" and mine then
            StaticPopup_Show("LEELUI_BIS_SETNAME", L("세트 이름 바꾸기"), nil, { def = mine.name, fn = function(t)
                t = (t or ""):gsub("^%s+", ""):gsub("%s+$", ""); if t ~= "" then mine.name = t end; Refresh() end })
        elseif what == "del" and mine then
            StaticPopup_Show("LEELUI_BIS_SETDEL", (L("내 세트 \"%s\" 를 지울까요?")):format(mine.name), nil, { fn = function()
                table.remove(MySets(), mi)
                -- 다른 역할이 가리키던 번호도 당겨요
                local d = DB()
                for k, v in pairs(d.mine or {}) do if type(v) == "number" and k:find(Me(), 1, true) then if v == mi then d.mine[k] = nil elseif v > mi then d.mine[k] = v - 1 end end end
                Refresh() end })
        end
    end
    F.tabSet:SetPoint("LEFT", F.tabLv, "RIGHT", 6, 0)
    -- 다른 직업 보는 중: ✕ = 내 캐릭터로
    F.asX = CreateFrame("Button", nil, F); F.asX:SetSize(24, 24); F.asX:SetPoint("LEFT", F.tabSet, "RIGHT", 8, 0)
    F.asX.bg = ns.RoundRect(F.asX, 12, { 1, 1, 1 }, "BACKGROUND", 0, 0); F.asX.bg:SetColor({ 1, 1, 1 }, 0.08)
    F.asX.fs = ns.Font(F.asX, 14, C.tx); F.asX.fs:SetPoint("CENTER", 0, 1); F.asX.fs:SetText("×")
    F.asX:SetScript("OnClick", function() if F.pickMine then F.pickMine() end end)
    F.asX:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(L("내 캐릭터로 돌아가기")); GameTooltip:Show() end)
    F.asX:SetScript("OnLeave", function() GameTooltip:Hide() end)
    F.asX:Hide()
    F.tabSet:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(L("세트 고르기"))
        GameTooltip:AddLine(L("WoWSims 추천 세트 · ★ 내 세트를 골라요. 내 세트는 찾기 탭에서 [★ 1순위] [+ 대체] 로 채워요."), 1, 1, 1, true); GameTooltip:Show()
    end)
    F.tabSet:SetScript("OnLeave", function() GameTooltip:Hide() end)
    F.viewSlot = UTab(F, function() DB().view = "slot"; F.sel = nil; Refresh() end)
    F.viewPlace = UTab(F, function() DB().view = "find"; F.selFind = nil; Refresh() end)
    F.viewDung = UTab(F, function() DB().view = "dungeon"; F.selDung = nil; Refresh() end)
    -- [칸별 · 던전 · 찾기]
    F.viewPlace:SetPoint("TOPRIGHT", -300, -14)
    F.viewDung:SetPoint("RIGHT", F.viewPlace, "LEFT", -2, 0); F.viewSlot:SetPoint("RIGHT", F.viewDung, "LEFT", -2, 0)
    -- 찾기 보기 머리: 이름 칸 + 거르기 네 칸
    local ft = CreateFrame("Frame", nil, F); ft:SetHeight(120); ft:Hide()
    local fb = CreateFrame("EditBox", "LeelUI_BiSFind", ft)
    fb:SetHeight(28); fb:SetPoint("TOPLEFT", 0, 0); fb:SetPoint("TOPRIGHT", -90, 0)
    fb:SetAutoFocus(false); fb:SetFontObject(ChatFontNormal); fb:SetTextInsets(26, 8, 0, 0)
    if ns.FONT then pcall(fb.SetFont, fb, ns.FONT, 12, "") end
    ns.RoundRect(fb, 9, { 0.16, 0.11, 0.12 }, "BACKGROUND", 0, 0)
    local mg = fb:CreateTexture(nil, "ARTWORK"); mg:SetTexture("Interface\\Common\\UI-Searchbox-Icon"); mg:SetSize(13, 13); mg:SetPoint("LEFT", 8, -1)
    mg:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 1)
    fb.ph = ns.Font(fb, 11.5, { 0.48, 0.42, 0.40 }); fb.ph:SetPoint("LEFT", 26, 0); fb.ph:SetText(L("템 이름으로도 좁히기"))
    fb:SetScript("OnTextChanged", function(self) self.ph:SetShown(self:GetText() == ""); F.scroll = 0; Paint() end)
    fb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    fb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    F.findBox = fb
    ft.n = ns.Font(ft, 11, DIM); ft.n:SetPoint("LEFT", fb, "RIGHT", 10, 0)
    -- 네 칸: 얻는 곳 · 종류 · 세부 · 능력치
    -- 시안 R2: 다섯 칸을 둥근 띠 하나로 · 가는 세로선으로 나눠요
    ft.boxes = {}
    ft.band = CreateFrame("Frame", nil, ft); ft.band:SetHeight(42)
    ns.RoundRect(ft.band, 14, { 0.165, 0.114, 0.125 }, "BACKGROUND", 0, 0)
    ft.seps = {}
    for i = 1, 4 do
        local t = ft.band:CreateTexture(nil, "BORDER"); t:SetTexture(ns.WHITE); t:SetVertexColor(1, 1, 1, 0.08); t:SetSize(1, 30)
        ft.seps[i] = t
    end
    for i, lb in ipairs({ "얻는 곳", "종류", "세부", "부위", "능력치" }) do
        local bx = CreateFrame("Button", nil, ft.band); bx:SetHeight(38)
        bx.ol = { SetColor = function() end }
        local hl = ns.RoundRect(bx, 10, { 1, 1, 1 }, "BACKGROUND", 0, 0); hl:SetColor({ 1, 1, 1 }, 0)
        bx:SetScript("OnEnter", function(self) if not self.off then hl:SetColor({ 1, 1, 1 }, 0.04) end end)
        bx:SetScript("OnLeave", function() hl:SetColor({ 1, 1, 1 }, 0) end)
        bx.l = ns.Font(bx, 9.5, DIM); bx.l:SetPoint("TOPLEFT", 12, -5); bx.l:SetText(L(lb))
        bx.v = ns.Font(bx, 12.5); bx.v:SetPoint("TOPLEFT", 12, -19); bx.v:SetJustifyH("LEFT"); bx.v:SetWordWrap(false)
        bx.ar = bx:CreateTexture(nil, "ARTWORK"); bx.ar:SetTexture(ns.MEDIA .. "hb_down"); bx.ar:SetSize(10, 10); bx.ar:SetPoint("LEFT", bx.v, "RIGHT", 3, -1)
        bx:SetScript("OnClick", function(self) if self.off then return end; FindMenu(self, self.opts(), i == 5) end)
        ft.boxes[i] = bx
    end
    local m = CreateFrame("Frame", nil, F); m:SetFrameStrata("DIALOG"); m:Hide(); m:EnableMouse(true)
    ns.RoundRect(m, 10, { 0.12, 0.08, 0.09 }, "BACKGROUND", 0, 0)
    local mo = Outline(m, 10); mo:SetColor(C.acc, 0.45)
    m.b = {}
    for i = 1, 28 do
        local b = CreateFrame("Button", nil, m); b:SetHeight(24)
        local hl = ns.RoundRect(b, 7, { 1, 1, 1 }, "BACKGROUND", 0, 0); hl:SetColor({ 1, 1, 1 }, 0)
        b:SetScript("OnEnter", function() hl:SetColor({ 1, 1, 1 }, 0.07) end)
        b:SetScript("OnLeave", function() hl:SetColor({ 1, 1, 1 }, 0) end)
        b.ck = b:CreateTexture(nil, "ARTWORK"); b.ck:SetTexture(ns.MEDIA .. "circle"); b.ck:SetSize(7, 7); b.ck:SetPoint("LEFT", 9, 0)
        b.ck:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 1)
        b.fs = ns.Font(b, 12); b.fs:SetPoint("LEFT", 24, 0)
        m.b[i] = b
    end
    F:HookScript("OnHide", function() m:Hide() end)
    F.findMenu = m
    F.findTop = ft
    -- 진행 막대
    F.prog = ns.Font(F, 13); F.prog:SetPoint("TOPRIGHT", -150, -14)
    F.progBag = ns.Font(F, 11, GOLD); F.progBag:SetPoint("LEFT", F.prog, "RIGHT", 6, 0)
    local pb = CreateFrame("Frame", nil, F); pb:SetSize(180, 6); pb:SetPoint("TOPRIGHT", -44, -36)
    pb.bg = ns.RoundRect(pb, 3, { 1, 1, 1 }, "BACKGROUND", 0, 0); pb.bg:SetColor({ 1, 1, 1 }, 0.08)
    pb.fill = pb:CreateTexture(nil, "ARTWORK"); pb.fill:SetColorTexture(C.acc[1], C.acc[2], C.acc[3], 1); pb.fill:SetPoint("LEFT"); pb.fill:SetHeight(6)
    pb.bag = pb:CreateTexture(nil, "ARTWORK"); pb.bag:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1); pb.bag:SetPoint("LEFT", pb.fill, "RIGHT"); pb.bag:SetHeight(6)
    F.pb = pb
    F.prog:ClearAllPoints(); F.prog:SetPoint("BOTTOMLEFT", pb, "TOPLEFT", 0, 4)
    -- 거르기 줄
    local function Toggle(key, label)
        local t = CreateFrame("Button", nil, F); t:SetSize(140, 20)
        t.track = CreateFrame("Frame", nil, t); t.track:SetSize(30, 18); t.track:SetPoint("LEFT")
        t.tr = ns.RoundRect(t.track, 9, C.acc, "BACKGROUND", 0, 0)
        t.knob = t.track:CreateTexture(nil, "ARTWORK"); t.knob:SetTexture(ns.MEDIA .. "circle"); t.knob:SetSize(13, 13)
        t.fs = ns.Font(t, 11.5); t.fs:SetPoint("LEFT", t.track, "RIGHT", 6, 0); t.fs:SetText(L(label))
        function t:Paint()
            local on = DB()[key]
            if on then self.tr:SetColor(C.acc, 1) else self.tr:SetColor({ 1, 1, 1 }, 0.14) end
            self.knob:ClearAllPoints(); self.knob:SetPoint(on and "RIGHT" or "LEFT", self.track, on and "RIGHT" or "LEFT", on and -2.5 or 2.5, 0)
            self:SetWidth(36 + (self.fs:GetStringWidth() or 60))
        end
        t:SetScript("OnClick", function() DB()[key] = not DB()[key]; Refresh() end)
        return t
    end
    -- 낀 것 숨기기: 진행도 옆 눈 단추 (분홍 = 숨김 · 회색 = 보임)
    local ey = CreateFrame("Button", nil, F); ey:SetSize(58, 20); ey:SetPoint("RIGHT", pb, "LEFT", -14, 9)
    ey.bg = ns.RoundRect(ey, 10, { 1, 1, 1 }, "BACKGROUND", 0, 0)
    ey.ic = ey:CreateTexture(nil, "ARTWORK"); ey.ic:SetSize(14, 14); ey.ic:SetPoint("LEFT", 8, 0)
    ey.fs = ns.Font(ey, 10.5); ey.fs:SetShadowColor(0, 0, 0, 0); ey.fs:SetPoint("LEFT", 25, 0); ey.fs:SetText(L("낀 것"))
    function ey:Paint()
        local hide = DB().hideOn
        local c = hide and C.acc or DIM
        self.ic:SetTexture(ns.MEDIA .. (hide and "eye_off" or "eye")); self.ic:SetVertexColor(c[1], c[2], c[3], 1)
        self.fs:SetTextColor(c[1], c[2], c[3]); self.bg:SetColor(hide and C.acc or { 1, 1, 1 }, hide and 0.14 or 0.06)
        self:SetWidth(33 + (self.fs:GetStringWidth() or 24))
    end
    ey:SetScript("OnClick", function() DB().hideOn = not DB().hideOn; Refresh() end)
    ey:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(DB().hideOn and L("낀 것 숨기는 중") or L("낀 것도 보이는 중"))
        GameTooltip:AddLine(L("누르면 바꿔요"), 1, 1, 1); GameTooltip:Show()
    end)
    ey:SetScript("OnLeave", function() GameTooltip:Hide() end)
    F.eye = ey
    -- 던전 · 전체 드랍에만: 못 쓰는 템 숨기기
    F.tgBlk = Toggle("hideBlocked", "못 쓰는 템 숨기기")
    -- "던전" 보기: 템 · 우두머리 이름 찾기
    local eb = CreateFrame("EditBox", "LeelUI_BiSSearch", F)
    eb:SetSize(210, 24); eb:SetPoint("TOPLEFT", 16, -54)
    eb:SetAutoFocus(false); eb:SetFontObject(ChatFontNormal); eb:SetTextInsets(26, 8, 0, 0)
    if ns.FONT then pcall(eb.SetFont, eb, ns.FONT, 12, "") end
    ns.RoundRect(eb, 9, { 0.16, 0.11, 0.12 }, "BACKGROUND", 0, 0)
    local mag = eb:CreateTexture(nil, "ARTWORK"); mag:SetTexture("Interface\\Common\\UI-Searchbox-Icon"); mag:SetSize(13, 13); mag:SetPoint("LEFT", 8, -1)
    mag:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 1)
    eb.ph = ns.Font(eb, 11.5, { 0.48, 0.42, 0.40 }); eb.ph:SetPoint("LEFT", 26, 0); eb.ph:SetText(L("템 · 우두머리 찾기"))
    eb:SetScript("OnTextChanged", function(self) self.ph:SetShown(self:GetText() == ""); F.dSkip = 0; Paint() end)
    eb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    eb:Hide()
    F.search = eb
    F.note = ns.Font(F, 11, DIM); F.note:SetPoint("TOPRIGHT", -20, -61); F.note:SetJustifyH("RIGHT")
    -- "던전" 보기 안의 작은 전환: 노릴 템 (BiS · 업그레이드) / 전체 드랍
    F.dAll = Pill(F, 22, function() DB().dmode = "all"; F.dSkip = 0; Refresh() end); F.dAll:SetPoint("TOPRIGHT", -20, -56)
    F.dGood = Pill(F, 22, function() DB().dmode = "good"; F.dSkip = 0; Refresh() end); F.dGood:SetPoint("RIGHT", F.dAll, "LEFT", -4, 0)
    local line = F:CreateTexture(nil, "ARTWORK"); line:SetColorTexture(1, 1, 1, 0.07); line:SetHeight(1); F.line = line
    line:SetPoint("TOPLEFT", 14, -86); line:SetPoint("TOPRIGHT", -14, -86)
    -- 왼쪽 목록
    F.list = CreateFrame("Frame", nil, F); F.list:SetPoint("TOPLEFT", 14, -94); F.list:SetSize(LW, H - 130)
    F.list:EnableMouseWheel(true)
    F.list:SetScript("OnMouseWheel", function(_, d) F.scroll = math.max(0, (F.scroll or 0) - d); Paint() end)
    F.rows = {}
    F.more = ns.Font(F, 10.5, { 0.48, 0.42, 0.40 }); F.more:SetPoint("BOTTOMLEFT", 22, 14)
    -- 오른쪽 상세
    local D = CreateFrame("Frame", nil, F); D:SetPoint("TOPLEFT", LW + 26, -94); D:SetPoint("BOTTOMRIGHT", -14, 34)
    D.bg = ns.RoundRect(D, 11, { 1, 1, 1 }, "BACKGROUND", 0, 0); D.bg:SetColor({ 1, 1, 1 }, 0.035)
    F.D = D
    BuildModel()
    D:EnableMouseWheel(true)
    D:SetScript("OnMouseWheel", function(_, d)
        if (DB().view or "slot") ~= "dungeon" then return end
        -- 휠 = 그 네임드 템 안에서만 오르내려요 (다음 네임드는 위 얼굴을 눌러서)
        if d < 0 then
            if (F.dMore or 0) > 0 then F.dSkip = (F.dSkip or 0) + 2 else return end
        else
            if (F.dSkip or 0) > 0 then F.dSkip = math.max(0, F.dSkip - 2) else return end
        end
        Paint()
    end)
    D.icon = Icon(D, 46); D.icon:SetPoint("TOPLEFT", 16, -16)
    D.name = ns.Font(D, 17); D.name:SetPoint("TOPLEFT", 72, -18); D.name:SetJustifyH("LEFT"); D.name:SetWidth(330)
    D.sub = ns.Font(D, 11.5, DIM); D.sub:SetPoint("TOPLEFT", 72, -42)
    D.tag = Chip(D); D.tag:SetPoint("TOPRIGHT", -16, -20)
    -- 던전 입구 지역 칩 (14안): 「지금 레벨에 딱」 왼쪽 · 누르면 세계 지도 + 입구 길잡이
    D.loc = CreateFrame("Button", nil, D); D.loc:SetHeight(17)
    D.loc.bg = ns.RoundRect(D.loc, 8.5, C.acc, "BACKGROUND", 2, 0); D.loc.bg:SetColor(C.acc, 0.2)
    D.loc.edge = ns.RoundRect(D.loc, 8.5, C.acc, "BACKGROUND", 0, 0); D.loc.edge:SetColor(C.acc, 0.55)
    D.loc.bg2 = ns.RoundRect(D.loc, 7.5, { 0.12, 0.08, 0.09 }, "BACKGROUND", 1, 1)
    D.loc.ic = D.loc:CreateTexture(nil, "ARTWORK"); D.loc.ic:SetTexture(ns.MEDIA .. "pin"); D.loc.ic:SetSize(10, 10); D.loc.ic:SetPoint("LEFT", 7, 0)
    D.loc.ic:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 1)
    D.loc.fs = ns.Font(D.loc, 10.5, { 0.97, 0.82, 0.86 }); D.loc.fs:SetShadowColor(0, 0, 0, 0); D.loc.fs:SetPoint("LEFT", D.loc.ic, "RIGHT", 3, 0)
    D.loc:SetPoint("RIGHT", D.tag, "LEFT", -6, 0)
    D.loc:SetScript("OnEnter", function(self)
        self.bg:SetColor(C.acc, 0.35)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(self.fs:GetText() or "")
        GameTooltip:AddLine(L(self.xy and "누르면 세계 지도에 입구를 보여 주고 길잡이를 꽂아요" or "누르면 그 지역 세계 지도를 열어요"), 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    D.loc:SetScript("OnLeave", function(self) self.bg:SetColor(C.acc, 0.2); GameTooltip:Hide() end)
    D.loc:SetScript("OnClick", function(self) if self.key then ns.BiSShowEntrance(self.key) end end)
    D.loc:Hide()
    -- 던전 상세 머리: 그 던전 로딩 그림 띠 (A안) · 아래로 갈수록 · 왼쪽 글씨 쪽은 판 색으로 녹아요
    D.band = D:CreateTexture(nil, "BACKGROUND", nil, 2)
    D.band:SetPoint("TOPLEFT", 1, -1); D.band:SetPoint("TOPRIGHT", -1, -1); D.band:SetHeight(92)
    D.band:Hide()
    D.shade = D:CreateTexture(nil, "BACKGROUND", nil, 3)
    D.shade:SetTexture(ns.WHITE); D.shade:SetAllPoints(D.band); D.shade:Hide()
    D.lines = {}
    for i = 1, 14 do
        local fs = ns.Font(D, 12.5); fs:SetJustifyH("LEFT"); fs:SetWordWrap(true); fs:SetWidth(W - LW - 90)
        D.lines[i] = fs
    end
    D.dots = {}
    for i = 1, 4 do
        local d = D:CreateTexture(nil, "ARTWORK"); d:SetTexture(ns.MEDIA .. "circle"); d:SetSize(18, 18)
        d.n = ns.Num and ns.Num(D, 12, { 0.11, 0.08, 0.09 }) or ns.Font(D, 11, { 0.11, 0.08, 0.09 }); d.n:SetPoint("CENTER", d, "CENTER", 0, 0)
        D.dots[i] = d
    end
    D.btns = {}
    for i = 1, 4 do D.btns[i] = OBtn(D, 28) end
    D.alts = {}
    for i = 1, 7 do
        local a = CreateFrame("Button", nil, D); a:SetHeight(42)
        a.bg = ns.RoundRect(a, 9, { 1, 1, 1 }, "BACKGROUND", 0, 0); a.bg:SetColor({ 1, 1, 1 }, 0.04)
        a.n = ns.Font(a, 11, DIM); a.n:SetPoint("CENTER", a, "LEFT", 19, 0)
        a.icon = Icon(a, 28); a.icon:SetPoint("LEFT", 36, 0)
        a.name = ns.Font(a, 12.5); a.name:SetPoint("TOPLEFT", 72, -6); a.name:SetJustifyH("LEFT"); a.name:SetWordWrap(false); a.name:SetWidth(260)
        a.chip = Chip(a); a.chip:SetPoint("TOPLEFT", 72, -22)
        a.sub = ns.Font(a, 10.5, DIM); a.sub:SetPoint("LEFT", a.chip, "RIGHT", 6, 0); a.sub:SetWordWrap(false); a.sub:SetWidth(220); a.sub:SetJustifyH("LEFT")
        a.gain = ns.Font(a, 13, GREEN); a.gain:SetPoint("RIGHT", -12, 0)
        D.alts[i] = a
    end
    D.dl = {}
    for i = 1, 24 do
        -- 던전 드랍 줄 (A안): 아이콘 40 · 이름 15 · 부위 · 오르는 % 18
        -- 던전 드랍 타일 (2칸): 아이콘 38 · 이름 13 · 아래 줄 = 부위 · 오르는 %
        local a = CreateFrame("Button", nil, D); a:SetHeight(54)
        a:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        a.bg = ns.RoundRect(a, 9, { 1, 1, 1 }, "BACKGROUND", 0, 0); a.bg:SetColor({ 1, 1, 1 }, 0.05)
        a.icon = Icon(a, 38); a.icon:SetPoint("LEFT", 8, 0); a.icon:EnableMouse(false)
        a.name = ns.Font(a, 13); a.name:SetPoint("TOPLEFT", 54, -10); a.name:SetJustifyH("LEFT"); a.name:SetWordWrap(false); a.name:SetWidth(150)
        a.slot = ns.Font(a, 11, DIM); a.slot:SetPoint("TOPLEFT", 54, -30); a.slot:SetJustifyH("LEFT")
        a.gain = ns.Font(a, 11.5, GREEN); a.gain:SetPoint("LEFT", a.slot, "RIGHT", 2, 0)
        D.dl[i] = a
    end
    D.chips = {}
    for i = 1, 18 do
        local c = CreateFrame("Button", nil, D); c:SetHeight(20)
        c.bg = ns.RoundRect(c, 10, { 1, 1, 1 }, "BACKGROUND", 0, 0)
        c.fs = ns.Font(c, 11); c.fs:SetShadowColor(0, 0, 0, 0); c.fs:SetPoint("CENTER")
        -- 작은 얼굴 (B안): 우두머리 칩은 숫자 대신 3D 얼굴 + 번호 · 별 뱃지
        local fc = CreateFrame("Frame", nil, c); fc:SetSize(26, 26); fc:SetPoint("CENTER")
        fc.rim = fc:CreateTexture(nil, "BACKGROUND", nil, 1); fc.rim:SetTexture(ns.MEDIA .. "circle"); fc.rim:SetPoint("TOPLEFT", -2, 2); fc.rim:SetPoint("BOTTOMRIGHT", 2, -2)
        fc.disc = fc:CreateTexture(nil, "BACKGROUND", nil, 2); fc.disc:SetTexture(ns.MEDIA .. "circle"); fc.disc:SetAllPoints(); fc.disc:SetVertexColor(0.16, 0.11, 0.12, 1)
        fc.model = CreateFrame("PlayerModel", nil, fc); fc.model:SetPoint("TOPLEFT", 2, -2); fc.model:SetPoint("BOTTOMRIGHT", -2, 2); fc.model:EnableMouse(false)
        fc.ic = fc:CreateTexture(nil, "ARTWORK"); fc.ic:SetPoint("CENTER"); fc.ic:SetSize(16, 16)
        -- H안: 안 고른 얼굴은 어두운 회색 막을 덮어 실루엣처럼 (마우스 = 색)
        fc.dim = CreateFrame("Frame", nil, fc); fc.dim:SetAllPoints(); fc.dim:SetFrameLevel(fc:GetFrameLevel() + 5)
        fc.dimT = fc.dim:CreateTexture(nil, "OVERLAY"); fc.dimT:SetTexture(ns.MEDIA .. "circle"); fc.dimT:SetAllPoints()
        fc.dimT:SetVertexColor(0.13, 0.12, 0.13, 0.72)
        fc.badge = CreateFrame("Frame", nil, fc); fc.badge:SetSize(13, 13); fc.badge:SetPoint("BOTTOMRIGHT", 4, -4); fc.badge:SetFrameLevel(fc:GetFrameLevel() + 6)
        fc.bt = fc.badge:CreateTexture(nil, "ARTWORK"); fc.bt:SetTexture(ns.MEDIA .. "circle"); fc.bt:SetAllPoints()
        fc.bn = ns.Font(fc.badge, 8.5, { 0.16, 0.08, 0.10 }); fc.bn:SetShadowColor(0, 0, 0, 0); fc.bn:SetPoint("CENTER", 0, 0)
        fc:Hide()
        c.face = fc
        D.chips[i] = c
    end
    -- 던전 상세: 우두머리 카드 (C안) · 왼쪽 동그란 얼굴(3D 모델) + 이름 + 드랍 · 템은 카드 안
    D.cards = {}
    for i = 1, 8 do
        local cd = CreateFrame("Frame", nil, D); cd:SetFrameLevel(D:GetFrameLevel())
        cd.bg = ns.RoundRect(cd, 11, { 1, 1, 1 }, "BACKGROUND", 0, 0)
        local fc = CreateFrame("Frame", nil, cd); fc:SetSize(40, 40); fc:SetPoint("TOPLEFT", 4, -4)
        fc.glow = fc:CreateTexture(nil, "BACKGROUND", nil, 0); fc.glow:SetTexture(ns.MEDIA .. "soft_glow"); fc.glow:SetPoint("CENTER"); fc.glow:SetSize(70, 70)
        fc.glow:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.55); fc.glow:SetBlendMode("ADD")
        fc.rim = fc:CreateTexture(nil, "BACKGROUND", nil, 1); fc.rim:SetTexture(ns.MEDIA .. "circle"); fc.rim:SetPoint("TOPLEFT", -2, 2); fc.rim:SetPoint("BOTTOMRIGHT", 2, -2)
        fc.disc = fc:CreateTexture(nil, "BACKGROUND", nil, 2); fc.disc:SetTexture(ns.MEDIA .. "circle"); fc.disc:SetAllPoints(); fc.disc:SetVertexColor(0.16, 0.11, 0.12, 1)
        fc.model = CreateFrame("PlayerModel", nil, fc); fc.model:SetPoint("TOPLEFT", 3, -3); fc.model:SetPoint("BOTTOMRIGHT", -3, 3)
        fc.ic = fc:CreateTexture(nil, "ARTWORK"); fc.ic:SetPoint("CENTER"); fc.ic:SetSize(24, 24)
        fc.badge = CreateFrame("Frame", nil, fc); fc.badge:SetSize(16, 16); fc.badge:SetPoint("BOTTOMRIGHT", 4, -4); fc.badge:SetFrameLevel(fc:GetFrameLevel() + 6)
        fc.bt = fc.badge:CreateTexture(nil, "ARTWORK"); fc.bt:SetTexture(ns.MEDIA .. "circle"); fc.bt:SetAllPoints()
        fc.bn = ns.Font(fc.badge, 9.5, { 0.16, 0.08, 0.10 }); fc.bn:SetShadowColor(0, 0, 0, 0); fc.bn:SetPoint("CENTER", 0, 0)
        cd.face = fc
        cd.name = ns.Font(cd, 17); cd.name:SetPoint("LEFT", fc, "RIGHT", 12, 0); cd.name:SetJustifyH("LEFT"); cd.name:SetWordWrap(false)
        cd.sub = ns.Font(cd, 11, DIM); cd.sub:SetPoint("LEFT", cd.name, "RIGHT", 10, -1); cd.sub:SetJustifyH("LEFT")
        cd:Hide()
        D.cards[i] = cd
    end
    D.empty = ns.Font(D, 13, DIM); D.empty:SetPoint("CENTER"); D.empty:SetText(L("왼쪽에서 하나 골라 주세요"))
    F.foot = ns.Font(F, 10.5, { 0.48, 0.42, 0.40 }); F.foot:SetPoint("BOTTOMRIGHT", -20, 14)
    F.foot:SetText(L("WoWSims Forever 기준 · wowsims.com/forever"))
    F:SetScript("OnShow", function() profs = nil; Refresh() end)
    F:HookScript("OnHide", function() if AS then AS = nil; wipe(statCache); wipe(candCache); if dropCache then wipe(dropCache) end end; F.pick:Hide() end)
    F:Hide()
end

-- 오른쪽 상세에 줄 쌓기
local function DetailReset(D)
    for _, fs in ipairs(D.lines) do fs:Hide() end
    for _, d in ipairs(D.dots) do d:Hide(); d.n:Hide() end
    for _, b in ipairs(D.btns) do b:Hide() end
    for _, a in ipairs(D.alts) do a:Hide() end
    for _, a in ipairs(D.dl or {}) do a:Hide() end
    for _, c in ipairs(D.chips or {}) do c:Hide() end
    D.icon:Hide(); D.tag:Hide(); D.name:SetText(""); D.sub:SetText(""); D.empty:Hide()
    if D.loc then D.loc:Hide() end
    if D.band then D.band:Hide(); D.shade:Hide() end
    for _, cd in ipairs(D.cards or {}) do cd:Hide() end
    D.name:ClearAllPoints(); D.name:SetPoint("TOPLEFT", 72, -18)
    D.sub:ClearAllPoints(); D.sub:SetPoint("TOPLEFT", 72, -42)
end
-- 그림 색을 위(진함) → 아래(투명)로, 그늘은 왼쪽(판 색) → 오른쪽(투명)으로
local function Grad(t, dir, r1, g1, b1, a1, r2, g2, b2, a2)
    local ok = CreateColor and pcall(t.SetGradient, t, dir, CreateColor(r1, g1, b1, a1), CreateColor(r2, g2, b2, a2))
    if not ok and t.SetGradientAlpha then pcall(t.SetGradientAlpha, t, dir, r1, g1, b1, a1, r2, g2, b2, a2) end
end

local function Line(D, y, text, color, size, x, n)
    local fs = D.lines[n]
    if not fs then return y end
    fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", x or 18, y)
    fs:SetFont(ns.FONT, size or 12.5, "")
    fs:SetWidth((D.inPane and (MW - 20) or (W - LW - 60)) - (x or 18))
    fs:SetText(text); color = color or C.tx; fs:SetTextColor(color[1], color[2], color[3]); fs:Show()
    return y - (fs:GetStringHeight() or 14) - 4
end
local function StatText(id, sfx)
    local st = Stats(id, sfx).stats
    local names = ns.GearStatName or {}
    local parts, keys = {}, {}
    for k in pairs(st) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do if k ~= "ARMOR" then parts[#parts + 1] = (names[k] or k) .. " +" .. math.floor(st[k] + 0.5) end end
    local d = Stats(id, sfx).dps
    if d then table.insert(parts, 1, (L("초당 공격력 %.1f")):format(d)) end
    return #parts > 0 and table.concat(parts, " · ") or L("특수 효과 (툴팁 확인)")
end

-- 시안 CB 요약 띠: 고른 템의 오름 · 능력치 · 지도 · 고정
-- 내 세트에 넣기 (세트가 없으면 지금 보이는 세트를 복사해서 "내 BiS" 를 만들어요) · 알림 + 되돌리기
local function Say(msg, undo)
    local t = F.sayF
    if not t then
        t = CreateFrame("Frame", nil, F); t:SetHeight(34); t:SetFrameStrata("DIALOG")
        ns.RoundRect(t, 17, { 0.18, 0.13, 0.14 }, "BACKGROUND", 0, 0)
        local o = Outline(t, 17); o:SetColor(GOLD, 0.8)
        t.fs = ns.Font(t, 12.5, C.tx); t.fs:SetPoint("LEFT", 16, 0)
        t.u = CreateFrame("Button", nil, t); t.u:SetSize(60, 24); t.u:SetPoint("RIGHT", -10, 0)
        t.u.fs = ns.Font(t.u, 11, DIM); t.u.fs:SetPoint("CENTER"); t.u.fs:SetText(L("되돌리기"))
        F.sayF = t
    end
    t.fs:SetText(msg)
    t.u:SetShown(undo ~= nil)
    t.u:SetScript("OnClick", function() if undo then undo() end; t:Hide(); Refresh() end)
    t:SetWidth((t.fs:GetStringWidth() or 200) + (undo and 100 or 34))
    t:ClearAllPoints(); t:SetPoint("BOTTOM", F.list, "BOTTOM", 0, 8)
    t:SetAlpha(1); t:Show(); t.t0 = GetTime()
    t:SetScript("OnUpdate", function(self)
        local e = GetTime() - self.t0
        if e > 3.5 then self:SetAlpha(math.max(0, 1 - (e - 3.5) * 2)) end
        if e > 4 then self:Hide(); self:SetScript("OnUpdate", nil) end
    end)
end
local function MineAdd(id, first)
    local set = ActiveMine()
    local made
    if not set then
        -- 지금 보이는 세트 (WoWSims · 고정 포함) 를 복사해서 시작
        local rows = BuildRows(DB())
        set = NewMine(L("내 BiS"), rows); made = true
    end
    local ri = MinePut(set, id, first)
    if not ri then return end
    local rn = L(ROWS[ri].name)
    local _, k = MineRank(id, set)
    local msg = "|cfff4c66a★ " .. set.name .. "|r · " .. rn .. " " .. (k == 1 and L("1순위로 넣었어요") or (L("대체 %d 로 넣었어요")):format(k or 2))
    if made then msg = msg .. "  |cffa8928f(" .. L("새 세트를 만들었어요") .. ")|r" end
    Refresh()
    Say(msg, (not made) and MineUndo or nil)
end
local function MineDrop(id)
    local set = ActiveMine()
    if not set then return end
    local copy = {}
    for ri, l in pairs(set.s) do copy[ri] = { unpack(l) } end
    mineUndo = { set = set, s = copy }
    MineRemove(set, id)
    Refresh()
    Say("|cfff4c66a★ " .. set.name .. "|r · " .. L("뺐어요"), MineUndo)
end

----------------------------------------------------------------------
-- 내 세트 나누기 (시안 X1 · X2 · X3)
--   글자: "LB1:직업:이름:칸=템.템;칸=템" (템 번호는 36진수)
--   채팅: "[르엘 BiS: 이름]" 을 르엘UI 쓰는 사람 채팅창에서 금빛 링크로 · 누르면 보낸 사람에게 애드온 귓말로 받아요
----------------------------------------------------------------------
local B36 = "0123456789abcdefghijklmnopqrstuvwxyz"
local function To36(n)
    n = math.floor(n); if n == 0 then return "0" end
    local s = ""
    while n > 0 do local r = n % 36; s = B36:sub(r + 1, r + 1) .. s; n = math.floor(n / 36) end
    return s
end
local function SafeName(n) return ((n or ""):gsub("[:;|%[%]]", " "):gsub("^%s+", ""):gsub("%s+$", "")) end
local function Encode(set, cls)
    local parts = {}
    for ri = 1, #ROWS do
        local l = set.s[ri]
        if l and #l > 0 then
            local ids = {}
            for _, id in ipairs(l) do ids[#ids + 1] = To36(id) end
            parts[#parts + 1] = ri .. "=" .. table.concat(ids, ".")
        end
    end
    return "LB1:" .. cls .. ":" .. SafeName(set.name) .. ":" .. table.concat(parts, ";")
end
local function Decode(str)
    str = (str or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local cls, name, body = str:match("^LB1:(%u+):([^:]*):(.*)$")
    if not cls then return end
    local set = { name = SafeName(name) ~= "" and SafeName(name) or L("가져온 세트"), s = {} }
    local n1, nA = 0, 0
    for ris, ids in body:gmatch("(%d+)=([%w%.]+)") do
        local ri = tonumber(ris)
        if ri and ROWS[ri] then
            local l = {}
            for x in ids:gmatch("[%w]+") do
                local id = tonumber(x, 36)
                if id and id > 0 then l[#l + 1] = id end
            end
            if #l > 0 then set.s[ri] = l; n1 = n1 + 1; nA = nA + #l - 1 end
        end
    end
    if n1 == 0 then return end
    return cls, set, n1, nA
end
local X
function XDialog(mode, code)
    if not X then
        X = CreateFrame("Frame", "LeelUI_BiSShare", UIParent); X:SetSize(540, 270); X:SetPoint("CENTER", 0, 60)
        X:SetFrameStrata("DIALOG"); X:EnableMouse(true); X:SetMovable(true); X:RegisterForDrag("LeftButton")
        X:SetScript("OnDragStart", X.StartMoving); X:SetScript("OnDragStop", X.StopMovingOrSizing)
        ns.RoundRect(X, 16, { 0.141, 0.094, 0.098 }, "BACKGROUND", 0, 0)
        local o = Outline(X, 16); o:SetColor(GOLD, 0.5)
        tinsert(UISpecialFrames, "LeelUI_BiSShare")
        X.title = ns.Font(X, 15, GOLD); X.title:SetPoint("TOPLEFT", 20, -18)
        X.sub = ns.Font(X, 11, DIM); X.sub:SetPoint("LEFT", X.title, "RIGHT", 10, 0)
        local cx = CreateFrame("Button", nil, X); cx:SetSize(24, 24); cx:SetPoint("TOPRIGHT", -12, -12)
        cx.fs = ns.Font(cx, 15, DIM); cx.fs:SetPoint("CENTER"); cx.fs:SetText("×"); cx:SetScript("OnClick", function() X:Hide() end)
        -- 글자 칸
        local eb = CreateFrame("EditBox", nil, X); eb:SetHeight(34); eb:SetPoint("TOPLEFT", 20, -52); eb:SetPoint("TOPRIGHT", -20, -52)
        eb:SetAutoFocus(false); eb:SetFontObject(ChatFontNormal); eb:SetTextInsets(12, 12, 0, 0); eb:SetMaxLetters(4000)
        if ns.FONT then pcall(eb.SetFont, eb, ns.FONT, 12, "") end
        X.ebBg = ns.RoundRect(eb, 10, { 0.07, 0.047, 0.05 }, "BACKGROUND", 0, 0)
        X.ebOl = Outline(eb, 10)
        eb:SetScript("OnEscapePressed", function() X:Hide() end)
        X.eb = eb
        -- 미리 보기 카드
        local cd = CreateFrame("Frame", nil, X); cd:SetPoint("TOPLEFT", 20, -98); cd:SetPoint("TOPRIGHT", -20, -98); cd:SetHeight(96)
        ns.RoundRect(cd, 12, GOLD, "BACKGROUND", 0, 0):SetColor(GOLD, 0.08)
        local co = Outline(cd, 12); co:SetColor(GOLD, 0.35)
        cd.n = ns.Font(cd, 13.5); cd.n:SetPoint("TOPLEFT", 14, -12)
        cd.s = ns.Font(cd, 11, DIM); cd.s:SetPoint("LEFT", cd.n, "RIGHT", 8, 0)
        cd.ic = {}
        for i = 1, 17 do
            local t = cd:CreateTexture(nil, "ARTWORK"); t:SetSize(26, 26); t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            t:SetPoint("TOPLEFT", 14 + (i - 1) * 28.5, -40); cd.ic[i] = t
        end
        cd.w = ns.Font(cd, 11, GOLD); cd.w:SetPoint("BOTTOMLEFT", 14, 10)
        X.card = cd
        -- 아래 줄
        X.hint = ns.Font(X, 11, DIM); X.hint:SetPoint("BOTTOMLEFT", 20, 26); X.hint:SetWidth(300); X.hint:SetJustifyH("LEFT")
        X.nameL = ns.Font(X, 11, DIM); X.nameL:SetPoint("BOTTOMLEFT", 20, 27); X.nameL:SetText(L("저장 이름"))
        local nb = CreateFrame("EditBox", nil, X); nb:SetSize(190, 28); nb:SetPoint("LEFT", X.nameL, "RIGHT", 10, 0)
        nb:SetAutoFocus(false); nb:SetFontObject(ChatFontNormal); nb:SetTextInsets(10, 10, 0, 0); nb:SetMaxLetters(24)
        if ns.FONT then pcall(nb.SetFont, nb, ns.FONT, 12, "") end
        ns.RoundRect(nb, 9, { 0.165, 0.114, 0.125 }, "BACKGROUND", 0, 0)
        local no = Outline(nb, 9); no:SetColor(C.acc, 0.7)
        nb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        X.nb = nb
        X.ok = OBtn(X, 30); X.ok:SetPoint("BOTTOMRIGHT", -20, 18)
        X.no = OBtn(X, 30); X.no:SetPoint("RIGHT", X.ok, "LEFT", -8, 0)
        X.no:SetScript("OnClick", function() X:Hide() end)
    end
    X.mode = mode
    local function Card(cls, set, n1, nA)
        local cd = X.card
        if not set then
            cd:Hide(); X:SetHeight(150); return
        end
        cd:Show(); X:SetHeight(270)
        cd.n:SetText("|cfff4c66a★|r " .. set.name)
        cd.s:SetText(ClassName(cls) .. " · " .. (L("1순위 %d칸 · 대체 %d")):format(n1 or 0, nA or 0))
        local k = 0
        for ri = 1, #ROWS do
            local l = set.s[ri]
            if l and l[1] then k = k + 1; local t = cd.ic[k]; if t then t:SetTexture(ItemIcon(l[1])); t:Show() end end
        end
        for i = k + 1, 17 do cd.ic[i]:Hide() end
        local me = select(2, UnitClass("player"))
        cd.w:SetText(cls ~= me and (L("%s 세트예요 · 저장하면 %s 로 볼 때 보여요")):format(ClassName(cls), ClassName(cls)) or "")
    end
    if mode == "export" then
        local set = ActiveMine()
        if not set then return end
        local cls = Me()
        local s = Encode(set, cls)
        X.title:SetText(L("내보내기")); X.sub:SetText(L("Ctrl+C 로 복사 · 다른 PC · 친구에게 붙여넣기"))
        X.ebOl:SetColor(C.acc, 0.9)
        X.eb:SetScript("OnTextChanged", function(self, user) if user then self:SetText(s); self:HighlightText() end end)
        X.eb:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        X.eb:SetScript("OnEnterPressed", function() X:Hide() end)
        X.eb:SetText(s)
        local _, _, n1, nA = Decode(s)
        Card(cls, set, n1, nA)
        X.nameL:Hide(); X.nb:Hide(); X.hint:Show()
        X.hint:SetText(L("르엘UI 가 있으면 세트 메뉴 > 가져오기"))
        X.ok:Set(L("닫기"), false); X.ok:SetScript("OnClick", function() X:Hide() end); X.no:Hide()
        X:Show(); X.eb:SetFocus(); X.eb:HighlightText()
    else
        X.title:SetText(L("내 세트 가져오기")); X.sub:SetText(code and L("채팅 링크로 받았어요") or L("글자를 붙여넣어 주세요 (Ctrl+V)"))
        X.ebOl:SetColor({ 1, 1, 1 }, 0.15)
        X.hint:Hide(); X.nameL:Show(); X.nb:Show(); X.no:Show()
        X.no:Set(L("취소"), false)
        local cur
        local function Check(text)
            local cls, set, n1, nA = Decode(text)
            cur = cls and { cls = cls, set = set } or nil
            Card(cls, set, n1, nA)
            X.nameL:SetShown(cur ~= nil); X.nb:SetShown(cur ~= nil)
            if cur then X.nb:SetText(set.name) end
            X.ok:SetAlpha(cur and 1 or 0.4)
            if not cur and text ~= "" then X.sub:SetText("|cffff8a8a" .. L("르엘 BiS 세트 글자가 아니에요") .. "|r") end
        end
        X.eb:SetScript("OnTextChanged", function(self) Check(self:GetText()) end)
        X.eb:SetScript("OnEditFocusGained", nil)
        X.eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        X.ok:Set(L("내 세트로 저장"), true, "ic_star")
        X.ok:SetScript("OnClick", function()
            if not cur then return end
            local nm = SafeName(X.nb:GetText()); if nm == "" then nm = cur.set.name end
            cur.set.name = nm
            local l = MySets(cur.cls)
            l[#l + 1] = cur.set
            local me = Me()
            if cur.cls == me then SetMine(#l) end
            X:Hide()
            if F and F:IsShown() then Refresh(); Say("|cfff4c66a★ " .. nm .. "|r · " .. (cur.cls == me and L("가져왔어요") or (L("%s 세트로 저장했어요")):format(ClassName(cur.cls)))) end
        end)
        X:Show()
        X.eb:SetText(code or "")
        Check(code or "")
        if not code then X.eb:SetFocus() end
    end
end
-- 채팅에 보내기: 채팅 입력칸에 "[르엘 BiS: 이름]" 을 넣어 줘요 (보내는 건 사람이)
function ChatShare()
    local set = ActiveMine()
    if not set then return end
    local txt = "[" .. L("르엘 BiS") .. ": " .. SafeName(set.name) .. "]"
    if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then ChatEdit_GetActiveWindow():Insert(txt)
    elseif ChatFrame_OpenChat then ChatFrame_OpenChat(txt) end
end

local function SumItem(row)
    local sum = F.sum
    if not sum or not F.modelOn then return end
    local id = row and row.target
    if not id then sum.gain:SetText(""); sum.gsub:SetText(""); sum.st:SetText(""); sum.c1:Hide(); sum.c2:Hide(); sum.badge:Hide(); sum.map:Hide(); sum.pin:Hide(); return end
    sum.badge:Show()
    local g = Gain(id, row.inv, row.sfx)
    local eqId = EqID(row.inv)
    local function Badge(text, sub, col)
        sum.gain:SetText(text); sum.gain:SetTextColor(col[1], col[2], col[3]); sum.gsub:SetText(sub or "")
        sum.badge.bg:SetColor(col, 0.13)
    end
    if row.status == "on" and eqId == id then Badge(L("낌"), L("지금 낀 템"), C.acc)
    elseif g and g < 0 then Badge(Pct(g, true), L("지금보다"), RED)
    elseif g then Badge(Pct(g, true), L("지금보다"), GREEN)
    elseif eqId then Badge(L("더 좋아요"), L("지금보다"), GREEN)
    else Badge(L("빈 칸"), L("끼면 바로 이득"), GOLD) end
    if AS then Badge(L("구경"), ClassName(AS.cls), GOLD) end
    local cls, _, fac = Me()
    local main = MainSource(It(id), fac)
    -- 능력치: 지금 낀 것과 비교해 오르면 초록 · 내리면 빨강
    local new = Stats(id, row.sfx).stats
    local old = (not AS and eqId ~= id and ns.GearSlotStats and ns.GearSlotStats(row.inv)) or {}
    local names = ns.GearStatName or {}
    local keys, seen = {}, {}
    for k in pairs(new) do if not seen[k] then seen[k] = true; keys[#keys + 1] = k end end
    for k in pairs(old) do if not seen[k] and names[k] then seen[k] = true; keys[#keys + 1] = k end end
    local diffs = {}
    for _, k in ipairs(keys) do
        local d = (new[k] or 0) - (old[k] or 0)
        if math.abs(d) >= 0.5 and k ~= "ARMOR" then diffs[#diffs + 1] = { k, d } end
    end
    table.sort(diffs, function(a, b) if (a[2] > 0) ~= (b[2] > 0) then return a[2] > 0 end return math.abs(a[2]) > math.abs(b[2]) end)
    local parts = {}
    for i, x in ipairs(diffs) do
        if i > 7 then break end
        local v = math.floor(math.abs(x[2]) + 0.5)
        parts[#parts + 1] = "|cffa8928f" .. L(names[x[1]] or x[1]) .. "|r " .. (x[2] > 0 and ("|cff86dc9c+" .. v) or ("|cffff8a8a-" .. v)) .. "|r"
    end
    sum.st:SetText(table.concat(parts, "   "))
    -- 얻는 곳: 알약 두 개 (어디서 · 나머지)
    local line = main and SourceLine(main) or ""
    local a1, rest = line:match("^(.-) · (.*)$")
    a1 = a1 or line
    local sk = main and main[1] or "x"
    sum.c1:Set(L(SRC_NAME[sk] or "") .. (a1 ~= "" and (" · " .. a1) or ""), C.acc)
    if rest and rest ~= "" then sum.c2:Set(rest, DIM); sum.c2:Show() else sum.c2:Hide() end
    local pins = DB().pins
    local pinned = not ActiveMine() and pins[row.idx] == id
    local _, mk = MineRank(id)
    if pinned then sum.pin:Set(L("고정 풀기"), true, "ic_star")
    elseif mk == 1 then sum.pin:Set(L("내 세트 1순위 · 누르면 빼기"), true, "ic_star")
    else sum.pin:Set(L("내 세트 1순위로 넣기"), false, "li_star") end
    sum.pin:Show()
    sum.pin:SetScript("OnClick", function()
        if not pinned then
            if mk == 1 then MineDrop(id) else MineAdd(id, true) end
            return
        end
        if pins[row.idx] == id then pins[row.idx] = nil else pins[row.idx] = id end
        F.sel = row.idx; Refresh()
    end)
    if main and main[1] == "d" and main[4] ~= "" then
        sum.map:Set(L("경로"), true, "hb_map"); sum.map:SetScript("OnClick", function() ShowRoute(main) end); sum.map:Show()
    elseif main and (main[1] == "v" or main[1] == "q" or (main[1] == "d" and main[2] > 0)) then
        sum.map:Set(L("지도"), true, "pin"); sum.map:Show()
        sum.map:SetScript("OnClick", function() if not MarkSource(main) then print("|cfff2b3c2[" .. L("르엘 BiS") .. "]|r " .. L("위치를 몰라요 (Questie 가 있으면 알 수 있어요)")) end end)
    else sum.map:Hide() end
    sum.st:SetPoint("RIGHT", sum.map:IsShown() and sum.map or sum.pin, "LEFT", -10, 0)
    -- 알약이 길면 오른쪽 단추 앞에서 잘라요
    local maxW = (sum:GetWidth() or 500) - 74 - 30 - 90
    if (sum.c1:GetWidth() or 0) > maxW then sum.c1:SetWidth(maxW); sum.c2:Hide()
    elseif sum.c2:IsShown() and (sum.c1:GetWidth() + sum.c2:GetWidth() + 5) > maxW then sum.c2:Hide() end
end
local function DetailItem(row)
    F.lookRow = row
    local okS, errS = pcall(SumItem, row)
    if not okS and not F.sumErr then F.sumErr = true; print("|cfff2b3c2[르엘 BiS]|r " .. tostring(errS)) end
    local D = F.D
    DetailReset(D)
    local id = row.target
    if not id then D.empty:SetText(row.twohand and L("양손 무기라 비워 둬요") or L("이 칸은 추천이 없어요")); D.empty:Show(); return end
    local t = It(id)
    local cls, _, fac, lv = Me()
    local n, q = ItemName(id)
    D.icon:Set(id)
    local sx = row.sfx and B.sfx and B.sfx[id .. ":" .. row.sfx]
    D.name:SetText(n .. (sx and ("  |cffa8928f" .. sx[2] .. "|r") or "")); local qc = QColor(q); D.name:SetTextColor(qc[1], qc[2], qc[3])
    D.sub:SetText(row.r.name .. " · " .. (L("%d레벨")):format(NeedLevel(t, cls)) .. " · " .. (L("아이템 레벨 %d")):format(t[7]))
    if row.pinned and DB().pins[row.idx] == id then D.tag:Plain(L("내 목표"), GOLD, true)
    elseif F.mode == "set" then D.tag:Plain("BiS|cff8a7a78 · " .. ((F.setName or ""):match("^(%S+)") or "") .. "|r", GOLD, true)
    else D.tag:Plain(L("능력치 추천"), GREEN, false) end
    local idx = 1
    local y = -76
    -- 녹색 무작위 속성 템이 BiS 일 때: 왜 이게 BiS 인지 · 같은 이름 다른 속성은 아니에요
    if sx then
        y = Line(D, y, (L("녹색 템이지만 \"%s\" 속성이 붙은 것만 BiS예요. 이 단계엔 이 칸에 이만한 능력치를 주는 템이 드물어서 시뮬이 이걸 골랐어요. 경매장에서 이름 뒤 \"%s\" 를 꼭 확인하세요.")):format(sx[2], sx[2]), GOLD, 11.5, nil, idx); idx = idx + 1
        y = y - 4
    end
    y = Line(D, y, L("왜 좋아요"), C.acc, 12.5, nil, idx); idx = idx + 1
    y = Line(D, y, StatText(id, row.sfx), { 0.12, 1, 0 }, 12, nil, idx); idx = idx + 1
    local g = Gain(id, row.inv, row.sfx)
    local eq = EqID(row.inv)
    if row.status == "on" and eq == id then y = Line(D, y, L("지금 끼고 있어요"), GREEN, 12, nil, idx)
    elseif g then
        y = Line(D, y, (L("지금 %s보다 %s")):format(row.r.name, (g >= 0 and "|cff7fdc9a" or "|cffff8a8a") .. Pct(g, true) .. "|r") .. "  |cff8a7a78(" .. L("르엘 장비 무게") .. ")|r", C.tx, 12, nil, idx)
    else y = Line(D, y, (L("%s 칸이 비어 있어요")):format(row.r.name), GOLD, 12, nil, idx) end
    idx = idx + 1
    y = y - 8
    y = Line(D, y, L("얻는 법"), C.acc, 12.5, nil, idx); idx = idx + 1
    -- 얻는 곳 (최대 3개)
    local shown = 0
    local main = MainSource(t, fac)
    local list = { main }
    for _, s in ipairs(t[13]) do if s ~= main and #list < 3 and not (s[1] == "d" and s[6] == 1) and not (s[1] == "q" and s[5] == 1) and s[1] ~= "p" then list[#list + 1] = s end end
    for i, s in ipairs(list) do
        if s then
            local dot = D.dots[i]
            local col = SRC_COL[s[1]] or DIM
            dot:ClearAllPoints(); dot:SetPoint("TOPLEFT", 18, y + 1); dot:SetVertexColor(col[1], col[2], col[3], 1); dot:Show()
            dot.n:SetText(i); dot.n:Show()
            local head = (SRC_NAME[s[1]] and L(SRC_NAME[s[1]]) or "") .. " · " .. SourceLine(s)
            local sub
            if s[1] == "d" and s[4] ~= "" then sub = L("르엘 지도에 던전 경로가 있어요 · 금빛 = 이 템")
            elseif s[1] == "c" then sub = HasProf(s[2]) and (L("내 %s %d")):format(ProfName(s[2]), HasProf(s[2])) or (L("%s 없어요 · 경매장에서 사거나 만들어 달라고 하세요")):format(ProfName(s[2]))
            elseif s[1] == "r" then sub = L("평판 상인에게서 사요")
            elseif s[1] == "q" then sub = L("퀘스트 보상 · 시작 NPC 를 지도에 표시할 수 있어요")
            elseif s[1] == "v" then sub = L("상인 위치를 지도에 표시할 수 있어요")
            elseif s[1] == "w" then sub = L("정해진 몹이 없어요 · 경매장에서 이름으로 찾는 게 빨라요") end
            y = Line(D, y, head, C.tx, 12.5, 44, idx); idx = idx + 1
            if sub then y = Line(D, y, sub, (s[1] == "c" and not HasProf(s[2])) and RED or DIM, 11, 44, idx); idx = idx + 1 end
            y = y - 6
            shown = shown + 1
        end
    end
    if row.blocked then y = Line(D, y, (L("지금은 못 써요: %s")):format(row.blocked), RED, 12, nil, idx); idx = idx + 1 end
    -- 단추
    y = y - 4
    local bx = 18
    local function Btn(i, text, main, fn)
        local b = D.btns[i]
        b:Set(text, main); b:ClearAllPoints(); b:SetPoint("TOPLEFT", bx, y)
        b:SetScript("OnClick", fn); b:Show()
        bx = bx + b:GetWidth() + 8
    end
    local bi = 1
    if main and main[1] == "d" and main[4] ~= "" then Btn(bi, L("던전 경로 보기 ★"), true, function() ShowRoute(main) end); bi = bi + 1 end
    if main and (main[1] == "v" or main[1] == "q" or (main[1] == "d" and main[4] == "" and main[2] > 0)) then
        Btn(bi, L("지도에 표시"), bi == 1, function() if not MarkSource(main) then print("|cfff2b3c2[" .. L("르엘 BiS") .. "]|r " .. L("위치를 몰라요 (Questie 가 있으면 알 수 있어요)")) end end); bi = bi + 1
    end
    local pins = DB().pins
    local pinned = pins[row.idx] == id
    Btn(bi, pinned and L("고정 풀기") or L("목표로 고정"), false, function()
        if pins[row.idx] == id then pins[row.idx] = nil
        else
            pins[row.idx] = id
            print("|cfff2b3c2[" .. L("르엘 BiS") .. "]|r " .. (L("%s 칸 목표: %s · 맨 위에 ★ 로 보여요 · 얻으면 토끼가 알려 줘요")):format(L(row.r.name), (ItemName(id))))
        end
        F.sel = row.idx; Refresh()
    end)
    y = y - 40
    -- 대신 낄 것
    if #row.alts > 0 then
        y = Line(D, y, L("못 구하면 대신"), C.acc, 12.5, nil, idx); idx = idx + 1
        local bottom = -((D:GetHeight() or 480) - 8)
        for i, aid in ipairs(row.alts) do
            local a = D.alts[i]
            if not a or y - 42 < bottom then break end
            local an, aq = ItemName(aid)
            a:ClearAllPoints(); a:SetPoint("TOPLEFT", 14, y); a:SetPoint("RIGHT", D, "RIGHT", -14, 0)
            a.n:SetText((row.pinned and aid == row.orig) and "BiS" or (i + 1)); a.icon:Set(aid); a.name:SetText(an); local c2 = QColor(aq); a.name:SetTextColor(c2[1], c2[2], c2[3])
            local at = It(aid); local s = MainSource(at, fac)
            a.chip:Set(L(SRC_NAME[s and s[1] or "x"] or ""), SRC_COL[s and s[1] or "x"] or DIM)
            a.sub:SetText(SourceLine(s))
            local ag = Gain(aid, row.inv)
            a.gain:SetText(ag and Pct(ag, true) or "")
            a.gain:SetTextColor((ag or 0) >= 0 and GREEN[1] or RED[1], (ag or 0) >= 0 and GREEN[2] or RED[2], (ag or 0) >= 0 and GREEN[3] or RED[3])
            a:SetScript("OnClick", function() local r2 = {}; for k, v in pairs(row) do r2[k] = v end; r2.target = aid; r2.alts = {}; DetailItem(r2) end)
            a:Show()
            y = y - 46
        end
    end
end

----------------------------------------------------------------------
-- 던전 드랍: 내게 좋은 템 (A: 르엘 지도 우두머리 옆 · C: "던전" 보기)
----------------------------------------------------------------------
local dropIdx
local function DropIndex()
    if dropIdx then return dropIdx end
    dropIdx = {}
    for id, t in pairs(B.items) do
        for _, s in ipairs(t[13]) do
            if s[1] == "d" and s[4] ~= "" then
                local l = dropIdx[s[4]] or {}
                dropIdx[s[4]] = l
                l[#l + 1] = { id = id, stop = s[5] or 0 }
            end
        end
    end
    return dropIdx
end
local TYPE_INV = { [1] = { 1 }, [2] = { 2 }, [3] = { 3 }, [4] = { 15 }, [5] = { 5 }, [6] = { 9 }, [7] = { 10 }, [8] = { 6 }, [9] = { 7 }, [10] = { 8 }, [11] = { 11, 12 }, [12] = { 13, 14 }, [14] = { 18 } }
local function SlotsFor(t, cls)
    if t[1] == 13 then
        local h, w = t[4], t[3]
        if h == 3 or w == 5 or w == 7 then return { 17 } end
        if h == 2 and DUAL[cls] then return { 16, 17 } end
        return { 16 }
    end
    return TYPE_INV[t[1]]
end
local INV_NAME = { [1] = "머리", [2] = "목", [3] = "어깨", [15] = "등", [5] = "가슴", [9] = "손목", [10] = "손", [6] = "허리", [7] = "다리", [8] = "발", [11] = "반지", [12] = "반지", [13] = "장신구", [14] = "장신구", [16] = "무기", [17] = "보조", [18] = "원거리" }
-- 이 템을 끼면: 비어 있는 칸이 있으면 "빈 칸", 아니면 더 약한 칸보다 몇 % 
local function ItemGain(id, cls)
    local t = It(id)
    local invs = t and SlotsFor(t, cls)
    if not invs then return nil end
    if AS then return nil, invs[1] end
    local worst, winv
    for _, inv in ipairs(invs) do
        if not EqID(inv) then return nil, inv, true end
        local e = EqScore(inv) or 0
        if not worst or e < worst then worst, winv = e, inv end
    end
    for _, inv in ipairs(invs) do if EqID(inv) == id then return 0, inv end end
    return Gain(id, winv), winv
end
-- 지금 세트 목표 · 고정한 템
local function GoalSet()
    local db = DB()
    local cls = Me(); local role = MyRole()
    local sets = SetsFor(cls, role)
    local set = B.sets[sets[PickedSet(db, cls, role)] or sets[1] or 0]
    local g = {}
    local mine = ActiveMine()
    if mine then
        for _, l in pairs(mine.s) do if l[1] then g[l[1]] = true end end
        return g
    end
    if set then for _, id in pairs(set[6]) do g[id] = true end end
    for _, id in pairs(db.pins or {}) do g[id] = true end
    return g
end
-- 던전 하나: { [멈춤] = { {id, gain, bis, empty, inv}, ... } } · 개수 (BiS, 업그레이드)
-- 던전 하나의 전체 드랍: { [멈춤] = { {id, gain, bis, empty, inv, good, use, why}, ... } } · 개수 (전체, BiS, 업그레이드)
--   good = 내게 좋은 템 (BiS · 업그레이드 · 빈 칸) · use = 내가 낄 수 있는 템 · why = 못 쓰는 이유
dropCache = {}
local function DungeonDrops(key)
    if dropCache[key] then return unpack(dropCache[key]) end
    local list = DropIndex()[key]
    local out, nall, nb, nu = {}, 0, 0, 0
    if list then
        local cls, cid, fac, lv = Me()
        local goals = GoalSet()
        local seen = {}
        for _, e in ipairs(list) do
            local t = It(e.id)
            if t and not seen[e.id .. ":" .. e.stop] then
                seen[e.id .. ":" .. e.stop] = true
                local fits = Fits(t, cls, cid, fac)
                local later = (t[14] or 1) > (B.phase or 1)
                local need = NeedLevel(t, cls)
                local g, inv, empty = ItemGain(e.id, cls)
                local bis = goals[e.id] and true or false
                local use = fits and not later
                local why
                if later then why = L("다음 단계")
                elseif not fits then why = L("못 써요")
                elseif need > lv then why = (L("%d레벨")):format(need) end
                local good = use and (bis or (not AS and need <= lv + 3 and (empty or (g and g >= 1))))
                local l = out[e.stop] or {}
                out[e.stop] = l
                l[#l + 1] = { id = e.id, gain = g, bis = bis, empty = empty, inv = inv, good = good, use = use, why = why, q = t[8] }
                nall = nall + 1
                if good then if bis then nb = nb + 1 else nu = nu + 1 end end
            end
        end
        for _, l in pairs(out) do
            table.sort(l, function(a, b)
                local ra = (a.bis and a.use and 4) or (a.good and 3) or (a.use and 2) or 1
                local rb = (b.bis and b.use and 4) or (b.good and 3) or (b.use and 2) or 1
                if ra ~= rb then return ra > rb end
                if ra == 3 then return (a.empty and 999 or a.gain or 0) > (b.empty and 999 or b.gain or 0) end
                return (a.q or 0) > (b.q or 0)
            end)
        end
    end
    dropCache[key] = { out, nall, nb, nu }
    return out, nall, nb, nu
end
-- 르엘 지도가 불러요: [멈춤] = { {icon, name, slot, gain, bis}, ... }
_G.LeelUI_BiSDungeonDrops = function(key)
    B = B or ns.BiSData
    if not B or not key then return nil end
    wipe(eqCache); dropCache[key] = nil
    local out = DungeonDrops(key)
    local res = {}
    for stop, l in pairs(out) do
        if stop > 0 then
            local r = {}
            for _, it in ipairs(l) do
                if #r >= 4 or not it.good then break end
                local n = ItemName(it.id)
                r[#r + 1] = { icon = ItemIcon(it.id), name = n, slot = L(INV_NAME[it.inv] or ""), gain = (not it.empty) and it.gain or nil, gainText = (not it.empty and it.gain) and Pct(it.gain) or nil, bis = it.bis }
            end
            if #r > 0 then res[stop] = r end
        end
    end
    return res
end

-- 얻는 곳별 묶기
local function GroupKey(s)
    if not s then return "x", L("얻는 곳 모름") end
    local k = s[1]
    if k == "d" then
        if s[4] ~= "" then return "d:" .. s[4], ZoneName(s[3], s[4]) end
        return "z:" .. s[3], ZoneName(s[3]) ~= "" and ZoneName(s[3]) or L("월드 드랍")
    elseif k == "v" then return "v:" .. s[2], Join(ZoneName(s[3]), NpcName(s[2]))
    elseif k == "q" then return "q:" .. s[3], Join(ZoneName(s[3]), L("퀘스트"))
    elseif k == "c" then return "c:" .. s[2], ProfName(s[2])
    elseif k == "r" then return "r:" .. s[2], RepName(s[2]) .. " " .. L("평판")
    end
    if k == "w" then return "w", L("월드 드랍 · 경매장") end
    return "p", L("PvP")
end
local function Groups(rows)
    local _, _, fac = Me()
    local map, list = {}, {}
    for _, row in ipairs(rows) do
        if row.target and row.status ~= "on" then
            local s = MainSource(It(row.target), fac)
            local key, label = GroupKey(s)
            local g = map[key]
            if not g then g = { key = key, label = label, kind = s and s[1] or "x", src = s, rows = {} }; map[key] = g; list[#list + 1] = g end
            g.rows[#g.rows + 1] = row
            if row.blocked then g.blocked = row.blocked end
        end
    end
    table.sort(list, function(a, b)
        if #a.rows ~= #b.rows then return #a.rows > #b.rows end
        return ORDER[a.kind] < ORDER[b.kind]
    end)
    return list
end
local function DetailGroup(g)
    F.lookRow = g.rows and g.rows[1] or nil
    local D = F.D
    DetailReset(D)
    local col = SRC_COL[g.kind] or DIM
    D.name:SetText(g.label); D.name:SetTextColor(C.tx[1], C.tx[2], C.tx[3])
    D.sub:SetText((L("여기서 BiS %d개")):format(#g.rows))
    D.tag:Set(L(SRC_NAME[g.kind] or ""), col, true)
    local y, idx = -76, 1
    if g.blocked then y = Line(D, y, (L("막힌 것: %s")):format(g.blocked), RED, 12, nil, idx); idx = idx + 1 end
    y = Line(D, y, L("여기서 얻는 BiS"), C.acc, 12.5, nil, idx); idx = idx + 1
    for i, row in ipairs(g.rows) do
        if i > 3 then break end
        local a = D.alts[i]
        local an, aq = ItemName(row.target)
        a:ClearAllPoints(); a:SetPoint("TOPLEFT", 14, y); a:SetPoint("RIGHT", D, "RIGHT", -14, 0)
        a.n:SetText(""); a.icon:Set(row.target); a.name:SetText(row.r.name .. "  " .. an); local c2 = QColor(aq); a.name:SetTextColor(c2[1], c2[2], c2[3])
        local s = MainSource(It(row.target))
        a.chip:Set(L(SRC_NAME[s and s[1] or "x"] or ""), SRC_COL[s and s[1] or "x"] or DIM)
        a.sub:SetText(SourceLine(s))
        local ag = Gain(row.target, row.inv, row.sfx)
        a.gain:SetText(ag and Pct(ag, true) or L("빈 칸"))
        a.gain:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
        a:SetScript("OnClick", function() DB().view = "slot"; F.sel = row.idx; Refresh() end)
        a:Show()
        y = y - 48
    end
    if #g.rows > 3 then y = Line(D, y, (L("그 밖에 %d개")):format(#g.rows - 3), DIM, 11, nil, idx); idx = idx + 1 end
    y = y - 6
    local bx, bi = 18, 1
    local function Btn(text, main, fn)
        local b = D.btns[bi]; bi = bi + 1
        b:Set(text, main); b:ClearAllPoints(); b:SetPoint("TOPLEFT", bx, y); b:SetScript("OnClick", fn); b:Show()
        bx = bx + b:GetWidth() + 8
    end
    local s = g.src
    if s and s[1] == "d" and s[4] ~= "" then
        -- 이 던전에서 나오는 BiS 중 경로 멈춤이 있는 첫 번째를 금빛으로
        local best
        for _, row in ipairs(g.rows) do local ms = MainSource(It(row.target)); if ms and ms[5] and ms[5] > 0 then best = ms break end end
        Btn(L("던전 경로 보기 ★"), true, function() ShowRoute(best or s) end)
    end
    if s and (s[1] == "v" or s[1] == "q") then
        Btn(L("지도에 표시"), bi == 1, function() if not MarkSource(s) then print("|cfff2b3c2[" .. L("르엘 BiS") .. "]|r " .. L("위치를 몰라요 (Questie 가 있으면 알 수 있어요)")) end end)
    end
    y = y - 44
    y = Line(D, y, L("한 번 가면 여러 개를 얻는 곳부터 가면 좋아요"), DIM, 11, nil, idx)
end

-- C: 던전 목록 · 고른 던전의 우두머리별 드랍
-- 던전 자료에 한글 이름이 없는 우두머리 · 희귀몹: 게임에게 이름을 물어봐요 (내 클라이언트 언어로)
ns._bn = { asked = {} }   -- 파일 지역 변수가 200개를 넘지 않게 ns 안에
ns._bn.npc = {
    ["Sneed's Shredder"] = { 642 }, ["Deviate Faerie Dragon"] = { 5912 }, ["Deathsworn Captain"] = { 3872 },
    ["Bruegal Ironknuckle"] = { 1720 }, ["Razorfen Spearhide"] = { 4438 }, ["Earthcaller Halmgar"] = { 4842 },
    ["Blind Hunter"] = { 4425 }, ["Dark Iron Ambassador"] = { 6228 }, ["Ironspine"] = { 6489 },
    ["Azshir the Sleepless"] = { 6490 }, ["Fallen Champion"] = { 6488 }, ["Scarlet Commander Mograine"] = { 3976 },
    ["Zerillis"] = { 10082 }, ["Sergeant Bly"] = { 7604 }, ["Dustwraith"] = { 10081 }, ["Sandarr Dunereaver"] = { 10080 },
    ["Meshlok the Harvester"] = { 12237 }, ["Warder Stilgiss & Verek"] = { 9041, 9042 }, ["Panzor the Invincible"] = { 8923 },
    ["Old Ironbark"] = { 11491 }, ["Spirestone Butcher"] = { 9219 }, ["Spirestone Battle Lord, Spirestone Lord Magus"] = { 9218, 9217 },
    ["Bijou"] = { 10257 }, ["Crystal Fang"] = { 10376 }, ["Bannok Grimaxe"] = { 9596 }, ["Ghok Bashguud"] = { 9718 },
    ["Solakar Flamewreath"] = { 10264 }, ["Goraluk Anvilcrack"] = { 10899 }, ["Jed Runewatcher"] = { 10509 },
}
function ns.NpcName(id)
    if not id then return nil end
    ns.db.npcName = ns.db.npcName or {}
    local loc = (GetLocale and GetLocale()) or "?"
    local ck = loc .. ":" .. id
    if ns.db.npcName[ck] then return ns.db.npcName[ck] end
    local link = "unit:Creature-0-0-0-0-" .. id .. "-0000000000"
    local name
    if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
        local l1 = ok and type(data) == "table" and data.lines and data.lines[1]
        name = l1 and l1.leftText
    else
        if not ns._bn.tip then ns._bn.tip = CreateFrame("GameTooltip", "LeelUI_NpcScan", UIParent, "GameTooltipTemplate") end
        ns._bn.tip:SetOwner(WorldFrame, "ANCHOR_NONE"); ns._bn.tip:ClearLines()
        pcall(ns._bn.tip.SetHyperlink, ns._bn.tip, link)
        local fs = _G["LeelUI_NpcScanTextLeft1"]
        name = fs and fs:GetText()
        ns._bn.tip:Hide()
    end
    if type(name) == "string" and not (issecretvalue and issecretvalue(name)) and name ~= "" and name ~= RETRIEVING_DATA then
        ns.db.npcName[ck] = name
        return name
    end
    -- 처음엔 서버에 물어보는 중이라 비어 있어요 · 잠깐 뒤 다시
    if not ns._bn.asked[id] then ns._bn.asked[id] = true; C_Timer.After(2, function() ns._bn.asked[id] = nil end) end
    return nil
end
function ns._bn.hangul(t) return type(t) == "string" and t:find("[\234-\237][\128-\191][\128-\191]") ~= nil end
local function BossName(key, stop)
    local LD = _G.LeelMapDungeonData
    local route = LD and LD.routes and LD.routes[key]
    local st = route and route.stops[stop]
    if B and B.rboss and B.rboss[key] then st = nil end          -- 드랍 자료의 번호가 우선 (새 공격대)
    if not st then
        -- 경로 자료가 없는 새 공격대 (하이잘 정상 · 지하 심굴): 드랍 자료의 우두머리 이름
        local rb = B and B.rboss and B.rboss[key] and B.rboss[key][stop]
        if not rb then return nil end
        local nm = (not (ns.EnOn and ns.EnOn()) and ns.NpcName and ns.NpcName(rb[1])) or rb[2]
        return stop .. " · " .. nm
    end
    local n = 0
    for i = 1, stop do local s2 = route.stops[i]; if s2 and s2[1] == "boss" then n = n + 1 end end
    local nm = (ns.EnOn and ns.EnOn()) and st[6] or st[5]
    if not (ns.EnOn and ns.EnOn()) and not ns._bn.hangul(nm) then
        local ids = ns._bn.npc[st[6] or ""]
        if ids then
            local parts = {}
            for _, id in ipairs(ids) do local x = ns.NpcName(id); if x then parts[#parts + 1] = x end end
            if #parts == #ids then nm = table.concat(parts, " · ") end
        end
    end
    return (st[1] == "boss" and (n .. " · ") or "") .. (nm or "")
end
-- 검색: 템 이름 · 우두머리 이름 (대소문자 무시)
local function Query()
    local q = F and F.search and F.search:GetText() or ""
    q = q:gsub("^%s+", ""):gsub("%s+$", "")
    return q ~= "" and q:lower() or nil
end
local function Hit(q, id, boss)
    if not q then return true end
    local n = ItemName(id)
    if type(n) == "string" and n:lower():find(q, 1, true) then return true end
    if boss and boss:lower():find(q, 1, true) then return true end
    return false
end
-- 지금 보기 (노릴 템 / 전체 드랍 · 못 쓰는 것 숨기기 · 검색) 에 맞는 템인지
local function Shown(it, q, boss)
    local db = DB()
    if db.dmode == "all" then
        if not it.use and db.hideBlocked then return false end
    elseif not it.good then return false end
    return Hit(q, it.id, boss)
end
----------------------------------------------------------------------
-- 던전 로딩 그림 (시안 D2): 줄 뒤에 넓게 깔아요 · 파일 이름은 후보를 차례로 대 봐요
----------------------------------------------------------------------
local LS = "Interface\\Glues\\LoadingScreens\\"
local ART = {
    ragefire = { "LoadScreenRagefireChasm", "LoadScreenRagefire" },
    deadmines = { "LoadScreenDeadmines", "LoadScreenDeadMines" },
    wailingcaverns = { "LoadScreenWailingCaverns" },
    shadowfang = { "LoadScreenShadowfangKeep", "LoadScreenShadowFang", "LoadScreenShadowfang" },
    blackfathom = { "LoadScreenBlackfathomDeeps", "LoadScreenBlackFathomDeeps", "LoadScreenBlackfathom" },
    stockade = { "LoadScreenStormwindStockade", "LoadScreenStockades", "LoadScreenStockade", "LoadScreenStormwindJail" },
    razorfenkraul = { "LoadScreenRazorfenKraul" },
    gnomeregan = { "LoadScreenGnomeregan" },
    sm_graveyard = { "LoadScreenScarletMonastery", "LoadScreenMonastery", "LoadScreenScarletMonastary", "LoadScreenScarlet", "LoadScreenScarletMonestary", "LoadScreenScarletMonasteryGraveyard" },
    sm_library = { "LoadScreenScarletMonastery", "LoadScreenMonastery", "LoadScreenScarletMonastary", "LoadScreenScarlet", "LoadScreenScarletMonestary", "LoadScreenScarletMonasteryLibrary" },
    sm_armory = { "LoadScreenScarletMonastery", "LoadScreenMonastery", "LoadScreenScarletMonastary", "LoadScreenScarlet", "LoadScreenScarletMonestary", "LoadScreenScarletMonasteryArmory" },
    sm_cathedral = { "LoadScreenScarletMonastery", "LoadScreenMonastery", "LoadScreenScarletMonastary", "LoadScreenScarlet", "LoadScreenScarletMonestary", "LoadScreenScarletMonasteryCathedral" },
    razorfendowns = { "LoadScreenRazorfenDowns" },
    uldaman = { "LoadScreenUldaman" },
    zulfarrak = { "LoadScreenZulFarrak", "LoadScreenZulfarrak" },
    maraudon = { "LoadScreenMaraudon" },
    sunkentemple = { "LoadScreenSunkenTemple", "LoadScreenTempleOfAtalHakkar" },
    blackrockdepths = { "LoadScreenBlackrockDepths", "LoadScreenBlackRockDepths" },
    diremaul_east = { "LoadScreenDireMaul", "LoadScreenDiremaul" },
    diremaul_west = { "LoadScreenDireMaul", "LoadScreenDiremaul" },
    diremaul_north = { "LoadScreenDireMaul", "LoadScreenDiremaul" },
    lowerblackrock = { "LoadScreenBlackrockSpire", "LoadScreenBlackRockSpire", "LoadScreenLowerBlackrockSpire" },
    upperblackrock = { "LoadScreenBlackrockSpire", "LoadScreenBlackRockSpire", "LoadScreenUpperBlackrockSpire" },
    scholomance = { "LoadScreenScholomance" },
    stratholme = { "LoadScreenStratholme", "LoadScreenStrathome", "LoadScreenStratholmeOld", "LoadScreenStrat", "LoadScreenStratholmeDungeon", "LoadScreenCullingOfStratholme" },
    stratholme_ud = { "LoadScreenStratholme", "LoadScreenStrathome", "LoadScreenStratholmeOld", "LoadScreenStrat", "LoadScreenStratholmeDungeon", "LoadScreenCullingOfStratholme" },
    moltencore = { "LoadScreenMoltenCore" },
    onyxia = { "LoadScreenOnyxiasLair", "LoadScreenOnyxia", "LoadScreenOnyxiaLair", "LoadScreenOnyxiaslair", "LoadScreenOnyxiasLairRaid" },
    blackwinglair = { "LoadScreenBlackwingLair", "LoadScreenBlackWingLair" },
    zulgurub = { "LoadScreenZulGurub", "LoadScreenZulgurub" },
    ruinsofahnqiraj = { "LoadScreenAhnQirajRuins", "LoadScreenAQRuins", "LoadScreenRuinsofAhnQiraj", "LoadScreenRuinsOfAhnQiraj", "LoadScreenAQ20", "LoadScreenAhnQiraj20", "LoadScreenAhnQiraj", "LoadScreenAQ" },
    templeofahnqiraj = { "LoadScreenAhnQirajTemple", "LoadScreenAQTemple", "LoadScreenTempleofAhnQiraj", "LoadScreenTempleOfAhnQiraj", "LoadScreenAQ40", "LoadScreenAhnQiraj40", "LoadScreenAhnQiraj", "LoadScreenAQ" },
    naxxramas = { "LoadScreenNaxxramas" },
}
-- 게임 안에 로딩 그림이 없는 곳: 위키 그림을 줄 크기로 잘라 넣었어요 (media/lsa_*.tga · 512x128)
local OWN_ART = { onyxia = 1, ruinsofahnqiraj = 1, templeofahnqiraj = 1, hallofthanes = 1, ruinsoflordaeron = 1,
    excavationsite = 1, dalaran = 1, blackmawhold = 1, alcazprison = 1,
    drownedcity = 1, kroldok = 1, shapersterrace = 1 }   -- 포에버 새 던전 3곳: WoW Forever 위키 로딩 그림
local artCache, artProbe = {}, nil
-- 이 경로의 그림이 게임에 있나: 붙여 보고 파일 번호가 잡히면 있어요
local function HasTex(path)
    if not artProbe then artProbe = UIParent:CreateTexture(nil, "BACKGROUND"); artProbe:Hide() end
    artProbe:SetTexture(nil)
    local ok, r = pcall(artProbe.SetTexture, artProbe, path)
    if not ok or r == false then return false end
    local t = artProbe:GetTexture()
    return type(t) == "number" and t > 0
end
local function DungeonArt(key)
    if artCache[key] ~= nil then return artCache[key] or nil end
    local found = false
    local db = DB()
    -- 시험 명령으로 직접 고른 그림이 있으면 그것
    local pick = db.art and db.art[key]
    if pick then found = pick
    elseif OWN_ART[key] then found = ns.MEDIA .. "lsa_" .. key
    else
        for _, n in ipairs(ART[key] or {}) do
            for _, suf in ipairs({ "Wide", "_Wide", "" }) do   -- 넓은 그림이 있으면 그걸 먼저
                if HasTex(LS .. n .. suf) then found = LS .. n .. suf break end
            end
            if found then break end
        end
    end
    artCache[key] = found
    return found or nil
end
ns.BiSArtTest = function()
    -- /르엘던전그림 : 던전마다 찾은 로딩 그림을 한 화면에
    local f = _G.LeelUI_BiSArtTest
    if not f then
        f = CreateFrame("Frame", "LeelUI_BiSArtTest", UIParent); f:SetSize(1090, 640); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG")
        ns.RoundRect(f, 16, { 0.11, 0.075, 0.08 }, "BACKGROUND", 0, 0)
        tinsert(UISpecialFrames, "LeelUI_BiSArtTest"); f:EnableMouse(true)
        local t = ns.Font(f, 14, C.acc); t:SetPoint("TOPLEFT", 16, -12); t:SetText(L("르엘 BiS · 던전 로딩 그림 시험 (ESC 닫기)"))
        f.cells = {}
    end
    wipe(artCache)
    local LD = _G.LeelMapDungeonData
    local list = LD and LD.dungeons or {}
    local n = 0
    for i, d in ipairs(list) do
        if i <= 42 then
            n = i
            local c = f.cells[i]
            if not c then
                c = CreateFrame("Frame", nil, f); c:SetSize(148, 96)
                c.t = c:CreateTexture(nil, "ARTWORK"); c.t:SetPoint("TOPLEFT"); c.t:SetSize(148, 74)
                c.bg = c:CreateTexture(nil, "BACKGROUND"); c.bg:SetAllPoints(c.t); c.bg:SetColorTexture(1, 1, 1, 0.05)
                c.n = ns.Font(c, 10.5); c.n:SetPoint("TOPLEFT", c.t, "BOTTOMLEFT", 0, -3); c.n:SetWidth(148); c.n:SetJustifyH("LEFT"); c.n:SetWordWrap(false)
                f.cells[i] = c
            end
            c:ClearAllPoints(); c:SetPoint("TOPLEFT", 14 + ((i - 1) % 7) * 154, -40 - math.floor((i - 1) / 7) * 100)
            local art = DungeonArt(d.key)
            c.t:SetTexture(art or nil)
            c.n:SetText((art and "|cff86dc9c" or "|cffff8a8a") .. d.ko .. "|r |cffa8928f" .. (art and art:match("([^\\]+)$") or L("없음")) .. "|r")
            c:Show()
        end
    end
    for i = n + 1, #f.cells do f.cells[i]:Hide() end
    f:Show()
end
SLASH_LEELBISART1 = "/르엘던전그림"
SlashCmdList.LEELBISART = function() ns.BiSArtTest() end

-- 던전 입구 (세계 지도 번호 · x · y %): 클래식 던전은 알려진 입구 자리 · 포에버 새 던전은 던전 지도의 위 지도로
ns.BIS_ENTRANCE = {
    ragefire = { 1454, 52.0, 49.5 }, deadmines = { 1436, 42.6, 71.6 }, wailingcaverns = { 1413, 46.0, 36.6 },
    shadowfang = { 1421, 44.8, 67.8 }, blackfathom = { 1440, 14.2, 13.9 }, stockade = { 1453 },
    razorfenkraul = { 1413, 42.3, 89.9 }, gnomeregan = { 1426, 24.3, 39.8 },
    sm_graveyard = { 1420, 84.0, 30.6 }, sm_library = { 1420, 84.0, 30.6 }, sm_armory = { 1420, 84.0, 30.6 }, sm_cathedral = { 1420, 84.0, 30.6 },
    razorfendowns = { 1413, 50.8, 92.9 }, uldaman = { 1418, 44.6, 12.1 }, zulfarrak = { 1446, 38.7, 20.0 },
    maraudon = { 1443, 29.1, 62.5 }, sunkentemple = { 1435, 70.0, 54.8 },
    blackrockdepths = { 1428, 29.4, 38.3 }, lowerblackrock = { 1428, 29.4, 38.3 }, upperblackrock = { 1428, 29.4, 38.3 },
    moltencore = { 1428, 29.4, 38.3 }, blackwinglair = { 1428, 29.4, 38.3 },
    diremaul_east = { 1444, 59.2, 45.1 }, diremaul_west = { 1444, 59.2, 45.1 }, diremaul_north = { 1444, 59.2, 45.1 },
    scholomance = { 1422, 69.7, 73.2 }, stratholme = { 1423, 27.2, 11.6 }, stratholme_ud = { 1423, 43.6, 19.4 },
    onyxia = { 1445, 52.6, 77.0 }, zulgurub = { 1434, 53.9, 17.6 },
    ruinsofahnqiraj = { 1451, 28.6, 92.4 }, templeofahnqiraj = { 1451, 28.6, 92.4 }, naxxramas = { 1423, 39.9, 25.8 },
}
-- 파티 찾기가 불러요: 내 BiS 목표 템 · 그 템이 나오는 던전 (30초 기억)
function ns.BiSGoalInfo()
    B = B or ns.BiSData
    if not B then return {}, {} end
    local now = GetTime()
    if ns.bisGoalCache and now - ns.bisGoalCache.t < 30 then return ns.bisGoalCache.g, ns.bisGoalCache.d end
    local okG, g = pcall(GoalSet)
    g = okG and g or {}
    local dset = {}
    for key, list in pairs(DropIndex()) do
        for _, e in ipairs(list) do if g[e.id] then dset[key] = true; break end end
    end
    ns.bisGoalCache = { t = now, g = g, d = dset }
    return g, dset
end
-- 선입 보드가 불러요: 던전 그림 (경로 · 우리 그림인지 · 가로:세로)
function ns.BiSDungeonArt(key)
    B = B or ns.BiSData
    local art = key and DungeonArt(key)
    if not art then return nil end
    local own = OWN_ART[key] or (DB().art and DB().art[key])
    local aspect = own and 4 or (art:find("Wide", 1, true) and 16 / 9 or 4 / 3)
    return art, own and true or false, aspect
end
-- 선입 보드가 불러요: 드랍이 있는 던전 목록 · 던전 하나의 우두머리별 템
function ns.BiSSunipDungeons()
    B = B or ns.BiSData
    if not B then return {} end
    local LD = _G.LeelMapDungeonData
    local out = {}
    for key in pairs(DropIndex()) do
        local info
        if LD then for _, d in ipairs(LD.dungeons) do if d.key == key then info = d break end end end
        out[#out + 1] = { key = key, name = info and ((ns.EnOn and ns.EnOn()) and info.en or info.ko) or key,
            lo = info and info.lv and info.lv[1] or 0, hi = info and info.lv and info.lv[2] or 60 }
    end
    table.sort(out, function(a, b)
        if a.lo ~= b.lo then return a.lo < b.lo end
        if a.hi ~= b.hi then return a.hi < b.hi end
        return tostring(a.name) < tostring(b.name)
    end)
    return out
end
ns.BISMOUNT = { stratholme_ud = { [8] = 13335 } }          -- [던전] = { [우두머리 번호] = 탈것 템 }
-- 장비가 아닌데 선입하는 재료: 여러 우두머리와 잡몹이 같이 주는 것 (목록 맨 위에 따로)
ns.BISMAT = { scholomance = { 20520 } }          -- 암흑의 룬
function ns.BiSSunipBosses(key)
    B = B or ns.BiSData
    local list = B and key and DropIndex()[key]
    if not list then return {} end
    local by, seen = {}, {}
    for _, e in ipairs(list) do
        local st = e.stop or 0
        if not seen[e.id .. ":" .. st] then
            seen[e.id .. ":" .. st] = true
            by[st] = by[st] or {}
            table.insert(by[st], e.id)
        end
    end
    -- 장비가 아니라서 드랍 자료에 없는 탈것 (남작 · 만도키르 · 데칼): 그 우두머리 맨 앞에
    local first = {}
    for st, id in pairs(ns.BISMOUNT[key] or {}) do
        local t = by[st] or {}; by[st] = t; first[id] = true
        if not seen[id .. ":" .. st] then t[#t + 1] = id end
    end
    local out = {}
    for st, ids in pairs(by) do
        table.sort(ids, function(a, b)
            if (first[a] or false) ~= (first[b] or false) then return first[a] or false end
            local ta, tb = It(a), It(b)
            local qa, qb = ta and ta[8] or 1, tb and tb[8] or 1
            if qa ~= qb then return qa > qb end
            return a < b
        end)
        local nm = st > 0 and BossName(key, st) or nil
        local num = nm and tonumber(nm:match("^(%d+) · "))
        nm = nm and nm:gsub("^%d+ · ", "")
        out[#out + 1] = { st = st, num = num, name = (nm and nm ~= "") and nm or L("그 밖 (잡몹 · 상자)"), items = ids }
    end
    table.sort(out, function(a, b)
        if (a.st == 0) ~= (b.st == 0) then return b.st == 0 end
        return a.st < b.st
    end)
    if ns.BISMAT[key] then table.insert(out, 1, { st = -1, name = L("재료 (여러 우두머리 · 잡몹)"), items = { unpack(ns.BISMAT[key]) } }) end
    return out
end
function ns.BiSEntrance(key)
    local e = ns.BIS_ENTRANCE[key]
    if e and e[2] then return e[1], e[2], e[3] end
    -- 자리 자료가 없는 던전: 들어가 본 자리 · 게임 지도의 던전 표시 · 아는 지역 (DungeonQuest.lua)
    if ns.DQEntrance then
        local okQ, qm, qx, qy = pcall(ns.DQEntrance, key)
        if okQ and qm then return qm, qx, qy end
    end
    if e then return e[1] end
    -- 새 던전: 던전 지도(층)의 위 지도 = 입구가 있는 지역 (자리는 몰라요)
    local LD = _G.LeelMapDungeonData
    for _, d in ipairs(LD and LD.dungeons or {}) do
        if d.key == key and d.floors and d.floors[1] then
            local m = d.floors[1]
            for _ = 1, 4 do
                local info = C_Map.GetMapInfo(m)
                if not info or not info.parentMapID or info.parentMapID == 0 then return nil end
                m = info.parentMapID
                local pi = C_Map.GetMapInfo(m)
                if pi and pi.mapType == (Enum.UIMapType and Enum.UIMapType.Zone or 3) then return m end
            end
        end
    end
end
function ns.BiSShowEntrance(key)
    local m, x, y = ns.BiSEntrance(key)
    if not m then return end
    if InCombatLockdown and InCombatLockdown() then ns.Print(L("전투가 끝나고 열어 주세요.")) return end
    if x and C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(m) then
        pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(m, x / 100, y / 100))
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    end
    if not WorldMapFrame:IsShown() then pcall(ToggleWorldMap) end
    pcall(WorldMapFrame.SetMapID, WorldMapFrame, m)
    local info = C_Map.GetMapInfo(m)
    local nm
    for _, d in ipairs(_G.LeelMapDungeonData and _G.LeelMapDungeonData.dungeons or {}) do if d.key == key then nm = (ns.EnOn and ns.EnOn()) and d.en or d.ko end end
    if x then ns.Print((L("%s 입구에 길잡이를 꽂았어요 · %s %.0f, %.0f")):format(nm or key, info and info.name or "", x, y))
    else ns.Print((L("%s 는 %s 에 있어요 (입구 자리는 지도에서 확인해 주세요)")):format(nm or key, info and info.name or "")) end
end

local function DungeonList()
    local LD = _G.LeelMapDungeonData
    local _, _, _, lv = Me()
    local list = {}
    for key in pairs(DropIndex()) do
        local out, nall, nb, nu = DungeonDrops(key)
        local ok = (DB().dmode == "all" and nall > 0) or (DB().dmode ~= "all" and nb + nu > 0)
        local q = ok and Query()
        if q then
            ok = false
            for st, l in pairs(out) do
                local bn = st > 0 and BossName(key, st) or nil
                for _, it in ipairs(l) do if Shown(it, q, bn) then ok = true break end end
                if ok then break end
            end
        end
        if ok then
            local info
            if LD then for _, d in ipairs(LD.dungeons) do if d.key == key then info = d break end end end
            local lo, hi = info and info.lv and info.lv[1] or 0, info and info.lv and info.lv[2] or 60
            local away = (lv < lo and lo - lv) or (lv > hi and lv - hi) or 0
            list[#list + 1] = { key = key, name = info and ((ns.EnOn and ns.EnOn()) and info.en or info.ko) or key, lo = lo, hi = hi, nb = nb, nu = nu, nall = nall, away = away }
        end
    end
    -- 레벨 순 (시작 레벨 → 끝 레벨 → 이름)
    table.sort(list, function(a, b)
        if a.lo ~= b.lo then return a.lo < b.lo end
        if a.hi ~= b.hi then return a.hi < b.hi end
        return tostring(a.name) < tostring(b.name)
    end)
    return list
end
-- 우두머리 얼굴: 이름(영어)으로 몹 번호를 찾아 3D 모델 얼굴을 띄워요 (포에버엔 던전 도감 얼굴 그림이 없어요)
local BF = {}   -- 우두머리 카드 도우미 (파일 맨 위 지역 변수 한도 때문에 한 묶음으로)
function BF.NpcOfName(en)
    if not en then return nil end
    if not BF.npc then
        BF.npc = {}
        for id, nm in pairs((B or ns.BiSData).npc or {}) do BF.npc[(nm:gsub("%s+$", ""))] = id end
    end
    return BF.npc[en]
end
function BF.StopOf(key, st)
    local LD = _G.LeelMapDungeonData
    local rt = LD and LD.routes and LD.routes[key]
    return rt and rt.stops and rt.stops[st]
end
BF.SILVER = { 0.79, 0.83, 0.88 }
-- 3D 얼굴을 사진처럼: 움직임 멈춤 (모델이 늦게 불러와져도 다시) · 빛은 손대면 까매져서 그대로
function BF.Still(m)
    local function go()
        pcall(m.SetAnimation, m, 0)
        if m.FreezeAnimation then pcall(m.FreezeAnimation, m, 0, 0, 0) end
        if m.SetPaused then pcall(m.SetPaused, m, true) end
    end
    go()
    if not m.leelStill then
        m.leelStill = true
        pcall(m.HookScript, m, "OnModelLoaded", go)
    end
    if C_Timer then C_Timer.After(0.2, go) end
end
-- 동그라미 안에 3D 얼굴이 다 들어가게: 모델 칸을 원 안쪽 네모로 (모서리가 원 밖으로 안 삐져나와요)
function BF.Inset(fc)
    local w = fc:GetWidth() or 26
    local ins = math.ceil(w * 0.16)
    fc.model:ClearAllPoints(); fc.model:SetPoint("TOPLEFT", ins, -ins); fc.model:SetPoint("BOTTOMRIGHT", -ins, ins)
end
function BF.CardFace(fc, key, st, num)
    local stop = st > 0 and BF.StopOf(key, st)
    local kind = stop and stop[1] or "trash"
    local ring, bcol, btxt = C.acc, C.acc, num
    if kind == "rare" then ring, bcol, btxt = BF.SILVER, BF.SILVER, "★"
    elseif kind == "optional" then ring, bcol, btxt = GOLD, GOLD, "◆"
    elseif kind == "trash" then ring, bcol, btxt = { 0.36, 0.29, 0.30 }, nil, nil end
    fc.rim:SetVertexColor(ring[1], ring[2], ring[3], 1)
    local id = stop and BF.NpcOfName(stop[6])
    if id then
        fc.ic:Hide(); fc.model:Show()
        if fc.model.leelId ~= id then
            fc.model.leelId = id
            pcall(fc.model.ClearModel, fc.model)
            pcall(fc.model.SetCreature, fc.model, id)
            pcall(fc.model.SetPortraitZoom, fc.model, 1)
            BF.Still(fc.model)
        end
        BF.Inset(fc)
    else
        fc.model:Hide(); fc.model.leelId = nil
        fc.ic:Show(); fc.ic:SetTexture(ns.MEDIA .. "bunny"); fc.ic:SetVertexColor(0.8, 0.72, 0.7, 0.8)
    end
    if btxt then fc.bt:SetVertexColor(bcol[1], bcol[2], bcol[3], 1); fc.bn:SetText(btxt); fc.badge:Show() else fc.badge:Hide() end
    return kind
end
local function DungeonBand(D, key)
    local art = key and DungeonArt(key)
    if not art then return false end
    D.band:SetTexture(art)
    local w = math.max(200, (D:GetWidth() or 470) - 2)
    local want = w / 92                                   -- 띠의 가로 : 세로
    local own = OWN_ART[key] or (DB().art and DB().art[key])
    local aspect = own and 4 or (art:find("Wide", 1, true) and 16 / 9 or 4 / 3)
    local frac = math.min(1, aspect / want)               -- 그림 세로 중 띠에 들어갈 몫
    local top = own and (1 - frac) / 2 or math.max(0, 0.46 - frac / 2)   -- 로딩 그림은 가운데보다 살짝 위
    D.band:SetTexCoord(0, 1, top, top + frac)
    Grad(D.band, "VERTICAL", 1, 1, 1, 0, 1, 1, 1, 0.75)   -- 아래 = 투명 · 위 = 진하게
    local bg = { 0.1, 0.07, 0.075 }   -- 창 바탕 + 상세 칸 옅은 판
    Grad(D.shade, "HORIZONTAL", bg[1], bg[2], bg[3], 0.88, bg[1], bg[2], bg[3], 0)
    D.band:Show(); D.shade:Show()
    D.icon:Hide()
    D.name:ClearAllPoints(); D.name:SetPoint("TOPLEFT", 18, -20)
    D.sub:ClearAllPoints(); D.sub:SetPoint("TOPLEFT", 18, -44)
    return true
end
local function DetailDungeon(dg)
    F.lookRow = nil
    local D = F.D
    DetailReset(D)
    D.name:SetText(dg.name); D.name:SetTextColor(C.tx[1], C.tx[2], C.tx[3])
    D.sub:SetText((L("%d~%d레벨 · 드랍 %d개 · BiS %d · 업그레이드 %d")):format(dg.lo, dg.hi, dg.nall, dg.nb, dg.nu))
    if dg.away == 0 then D.tag:Set(L("지금 레벨에 딱"), GREEN, true) else D.tag:Set((L("%d레벨 차이")):format(dg.away), DIM, false) end
    do
        local m, x, y = ns.BiSEntrance(dg.key)
        local info = m and C_Map.GetMapInfo(m)
        if info and info.name then
            D.loc.key, D.loc.xy = dg.key, x and true or nil
            D.loc.fs:SetText(info.name)
            D.loc:SetWidth(7 + 10 + 3 + (D.loc.fs:GetStringWidth() or 40) + 8)
            D.loc:Show()
        end
    end
    local q = Query()
    local out = DungeonDrops(dg.key)
    local stops = {}
    for st in pairs(out) do stops[#stops + 1] = st end
    table.sort(stops, function(a, b) if a == 0 then return false end if b == 0 then return true end return a < b end)
    -- 한 줄씩 펼쳐서 (우두머리 머리줄 · 템) · 템이 하나도 없는 우두머리는 빼요
    local flat, heads, firstBis = {}, {}, nil
    for _, st in ipairs(stops) do
        local bossName = st > 0 and (BossName(dg.key, st) or L("우두머리")) or L("그 밖의 몹")
        local items = {}
        for _, it in ipairs(out[st]) do if Shown(it, q, bossName) then items[#items + 1] = it end end
        if #items > 0 then
            flat[#flat + 1] = { head = st, name = bossName, n = #items }
            heads[#heads + 1] = { st = st, at = #flat, name = bossName, bis = false }
            for _, it in ipairs(items) do
                flat[#flat + 1] = { it = it, st = st }
                if it.bis and it.use then heads[#heads].bis = true; if st > 0 and not firstBis then firstBis = st end end
            end
        end
    end
    -- 늘 네임드 하나씩: 고른 얼굴(없으면 첫 네임드)의 드랍만 · 휠 = 다음 · 이전 네임드
    local vf = {}
    F.dHeads = {}
    for k, h in ipairs(heads) do F.dHeads[k] = h.st end
    local hd
    for _, h in ipairs(heads) do if h.st == F.dFocus then hd = h end end
    if not hd and heads[1] then hd = heads[1]; F.dFocus = hd.st; F.dSkip = 0 end
    if hd then
        for j = hd.at, #flat do if j > hd.at and flat[j].head then break end; vf[#vf + 1] = flat[j] end
    end
    local first = flat[2] and flat[2].it
    if not DungeonBand(D, dg.key) and first then D.icon:Set(first.id) end
    -- 우두머리 칩 줄: 누르면 그 우두머리로 바로
    local cx, cy = 16, -70
    local dW = (D:GetWidth() or 470)
    for i, h in ipairs(heads) do
        local c = D.chips[i]
        if not c then break end
        local on = F.dFocus == h.st
        local w, hh
        if h.st > 0 then
            -- 작은 얼굴 칩: 보는 중 = 분홍 테 크게 · BiS = 금빛 테 · 희귀 = 은빛 별 · 선택 = 금빛 다이아
            local num = h.name:match("^(%d+) ·")
            local kind = BF.CardFace(c.face, dg.key, h.st, num)
            local sz = on and 32 or 26
            c.face:SetSize(sz, sz); BF.Inset(c.face); c.face:Show()
            local ring = (on and C.acc) or (h.bis and GOLD) or (kind == "rare" and BF.SILVER) or (kind == "optional" and GOLD) or { 0.33, 0.27, 0.28 }
            local bcol = (on and C.acc) or (h.bis and GOLD) or (kind == "rare" and BF.SILVER) or (kind == "optional" and GOLD) or { 0.55, 0.47, 0.48 }
            c.face.rim:SetVertexColor(ring[1], ring[2], ring[3], 1)
            c.face.bt:SetVertexColor(bcol[1], bcol[2], bcol[3], 1)
            c.face:SetAlpha(1)
            c.dimOn = not (on or h.bis)
            c.face.dim:SetShown(c.dimOn)
            c.bg:SetColor({ 1, 1, 1 }, 0); c.fs:SetText("")
            w, hh = sz + 6, 36
        else
            c.face:Hide()
            c.fs:SetText(L("기타"))
            w, hh = math.max(22, (c.fs:GetStringWidth() or 8) + 16), 22
            if on then c.bg:SetColor(C.acc, 1); c.fs:SetTextColor(0.11, 0.08, 0.09)
            else c.bg:SetColor({ 1, 1, 1 }, 0.08); c.fs:SetTextColor(C.tx[1], C.tx[2], C.tx[3]) end
        end
        c:SetSize(w, hh)
        if cx + w > dW - 16 then cx = 16; cy = cy - 40 end
        c:ClearAllPoints(); c:SetPoint("LEFT", D, "TOPLEFT", cx, cy - 18)
        c.head = h
        c:SetScript("OnClick", function()
            if F.dFocus ~= h.st then F.dFocus = h.st; F.dSkip = 0; Paint() end
        end)
        c:SetScript("OnEnter", function(self)
            if self.face then self.face.dim:Hide() end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(self.head.name, C.acc[1], C.acc[2], C.acc[3])
            GameTooltip:AddLine((L("템 %d개")):format(flat[self.head.at].n), 1, 1, 1)
            if self.head.bis then GameTooltip:AddLine(L("BiS 가 나와요"), GOLD[1], GOLD[2], GOLD[3]) end
            GameTooltip:AddLine(L("누르면 이 몹 템"), 0.66, 0.57, 0.56)
            GameTooltip:Show()
        end)
        c:SetScript("OnLeave", function(self) GameTooltip:Hide(); if self.face and self.dimOn then self.face.dim:Show() end end)
        c:Show()
        cx = cx + w + 6
    end
    if #heads == 0 then
        D.empty:SetText(q and L("검색한 템이 이 던전엔 없어요") or L("보여 줄 템이 없어요")); D.empty:Show()
    end
    -- 두 칸으로 촘촘하게
    local bottom = -((D:GetHeight() or 470) - 56)
    F.dSkip = math.max(0, math.min(F.dSkip or 0, math.max(0, #vf - 2)))
    local y, idx, n, more = cy - 42, 1, 0, 0
    local cellW = math.floor((dW - 24 - 20 - 6) / 2)
    local col = 0
    local i = F.dSkip + 1
    -- 우두머리 카드: 여는 곳(top) → 템을 다 놓은 뒤 높이를 맞춰 닫아요
    local cards, card, cardTop = 0, nil, 0
    local function CloseCard()
        if not card then return end
        if col == 1 then col = 0; y = y - 60 end
        card:SetHeight(math.max(48, cardTop - y + 4))
        y = y - 12
        card = nil
    end
    local function OpenCard(e, cont)
        if cards >= #D.cards then return false end
        cards = cards + 1
        card = D.cards[cards]
        cardTop = y
        card:ClearAllPoints(); card:SetPoint("TOPLEFT", 12, y); card:SetWidth(dW - 24)
        local st = e.st or e.head
        local num = e.name and e.name:match("^(%d+) ·")
        local kind = BF.CardFace(card.face, dg.key, st, num)
        local nm = (e.name or ""):gsub("^%d+ · ", "")
        card.order = num
        if kind == "rare" then nm = nm .. "  |cffc9d3e0" .. L("희귀 · 가끔 나와요") .. "|r"
        elseif kind == "optional" then nm = nm .. "  |cffe7c46a" .. L("선택") .. "|r" end
        card.name:SetText(nm)
        local nc = kind == "rare" and BF.SILVER or C.tx; card.name:SetTextColor(nc[1], nc[2], nc[3])
        card.name:SetWidth(math.min(dW - 200, (card.name:GetStringWidth() or 120) + 4))
        local hb, hu = 0, 0
        for j = (e.at or i) + 1, #vf do local x = vf[j]; if x.head then break end; if x.it.bis and x.it.use then hb = hb + 1 elseif x.it.good then hu = hu + 1 end end
        local sub = (card.order and (L("%s번째 우두머리 · ")):format(card.order) or "") .. (L("드랍 %d")):format(e.n or 0)
        if hb > 0 then sub = sub .. " · |cffe7c46aBiS " .. hb .. "|r" end
        if hu > 0 then sub = sub .. " · |cff86dc9c" .. (L("업그레이드 %d")):format(hu) .. "|r" end
        card.sub:SetText(sub)
        local t = kind == "rare" and { 0.12, 0.13, 0.16 } or { 1, 1, 1 }
        card.bg:SetColor(t, kind == "rare" and 0.9 or 0.045)
        card:Show()
        y = y - 52
        return true
    end
    while vf[i] do
        local e = vf[i]
        if e.head then
            CloseCard()
            if y - 110 < bottom then break end
            e.at = i
            if not OpenCard(e) then break end
        else
            if not card then
                -- 휠로 내려서 우두머리 줄 중간부터 보일 때: 그 우두머리 카드를 (이어서)로
                local h
                for j = i - 1, 1, -1 do if vf[j].head then h = vf[j]; h.at = j; break end end
                if not (h and OpenCard(h, true)) then break end
            end
            if (col == 0 and y - 54 < bottom) or n >= #D.dl then break end
            local it, st = e.it, e.st
            n = n + 1
            local a = D.dl[n]
            local nm, qq = ItemName(it.id)
            local tw = math.floor((dW - 24 - 6) / 2)
            a:ClearAllPoints(); a:SetPoint("TOPLEFT", 12 + col * (tw + 6), y); a:SetWidth(tw)
            a.icon:Set(it.id)
            local qc = QColor(qq)
            local pinned = false
            for _, pid in pairs(DB().pins) do if pid == it.id then pinned = true end end
            a.name:SetWidth(tw - 62)
            a.name:SetText((pinned and "|cfff4c66a★|r " or "") .. nm); a.name:SetTextColor(qc[1], qc[2], qc[3])
            a.name:SetAlpha(it.use and 1 or 0.45); a.icon:SetAlpha(it.use and 1 or 0.45)
            local sn
            for _, r in ipairs(ROWS) do if r.inv == it.inv then sn = r.name break end end
            a.slot:SetText(sn and (L(sn) .. " ·") or "")
            a.bg:SetColor({ 1, 1, 1 }, 0.05)
            if it.bis and it.use then a.gain:SetText("BiS"); a.gain:SetTextColor(GOLD[1], GOLD[2], GOLD[3]); a.bg:SetColor(GOLD, 0.12)
            elseif it.good and it.empty then a.gain:SetText(L("빈 칸")); a.gain:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
            elseif it.good then a.gain:SetText(Pct(it.gain or 0)); a.gain:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
            elseif it.why then a.gain:SetText(it.why); a.gain:SetTextColor(DIM[1], DIM[2], DIM[3])
            elseif it.gain and it.gain > -90 then a.gain:SetText(Pct(it.gain)); a.gain:SetTextColor(DIM[1], DIM[2], DIM[3])
            elseif it.gain then a.gain:SetText(L("별로")); a.gain:SetTextColor(DIM[1], DIM[2], DIM[3])
            else a.gain:SetText("") end
            if a.gain:GetText() == "" then a.slot:SetText(sn and L(sn) or "") end
            a.it = it
            a:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(self.it.id)
                GameTooltip:AddLine(" "); GameTooltip:AddLine(L("누르기 = 경로에서 이 우두머리 · 오른쪽 클릭 = 목표로 고정"), 0.66, 0.57, 0.56, true); GameTooltip:Show() end)
            a:SetScript("OnLeave", function() GameTooltip:Hide() end)
            a:SetScript("OnClick", function(_, btn)
                if btn == "RightButton" then
                    for ri, r in ipairs(ROWS) do
                        if r.inv == it.inv then
                            local pins = DB().pins
                            if pins[ri] == it.id then pins[ri] = nil else pins[ri] = it.id end
                            break
                        end
                    end
                    Refresh()
                elseif _G.LeelMap_DungeonPreview then
                    F:Hide(); _G.LeelMap_DungeonPreview(dg.key, st > 0 and st or nil)
                end
            end)
            a:Show()
            if col == 0 then col = 1 else col = 0; y = y - 60 end
        end
        i = i + 1
    end
    CloseCard()
    for j = i, #vf do if vf[j].it then more = more + 1 end end
    F.dMore = more
    if more > 0 then
        y = Line(D, y, (L("이 몹 템 %d개 더 · 휠을 내리면 보여요")):format(more), DIM, 11, nil, idx); idx = idx + 1
    end
    local b = D.btns[1]
    b:Set(L("던전 경로 보기 ★"), true); b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", 18, 12)
    b:SetScript("OnClick", function() if _G.LeelMap_DungeonPreview then F:Hide(); _G.LeelMap_DungeonPreview(dg.key, firstBis) end end)
    b:SetShown(_G.LeelMap_DungeonPreview ~= nil)
    local tip = D.lines[#D.lines]
    tip:ClearAllPoints(); tip:SetPoint("LEFT", b, "RIGHT", 12, 0); tip:SetFont(ns.FONT, 11, ""); tip:SetWidth(dW - b:GetWidth() - 60)
    tip:SetText(L("위 얼굴 = 우두머리 고르기 · 금빛 테 = BiS")); tip:SetTextColor(DIM[1], DIM[2], DIM[3]); tip:Show()
end

----------------------------------------------------------------------
-- "찾기" 보기 (시안 B): [얻는 곳] [종류] [세부] [능력치] 네 칸 + 이름
--   결과는 부위 제목 아래 2개씩 · 제목 누르면 그 부위 전부
----------------------------------------------------------------------
local FIND_STATS = { "SPD", "HEAL", "INT", "SPI", "MP5", "STR", "AGI", "STA", "AP", "RAP", "CRIT", "HIT", "DEF" }
local ARMOR_NAME = { [0] = "상관없음", "천", "가죽", "사슬", "판금" }
local WEAPON_NAME = { "도끼", "단검", "장착 무기", "둔기", "보조 장비", "장창", "방패", "지팡이", "검" }
local RANGED_NAME = { "활", "석궁", "총", "투척", "마법봉", "우상", "성서", "토템" }
local SLOT_NAME = { "머리", "목", "어깨", "등", "가슴", "손목", "손", "허리", "다리", "발", "반지", "장신구", "무기", "원거리" }
local SRC_OPT = { { nil, "전체" }, { "d", "던전" }, { "raid", "공격대" }, { "q", "퀘스트" }, { "c", "제작" }, { "v", "상인" }, { "r", "평판" }, { "w", "월드 드랍" }, { "p", "PvP" } }
local KIND_OPT = { { nil, "전체" }, { "armor", "방어구" }, { "weapon", "무기" }, { "acc", "장신구" } }
local KIND_OF = { [1] = "armor", [3] = "armor", [4] = "armor", [5] = "armor", [6] = "armor", [7] = "armor", [8] = "armor", [9] = "armor", [10] = "armor",
    [2] = "acc", [11] = "acc", [12] = "acc", [13] = "weapon", [14] = "weapon" }
local ARMOR_SLOT = { [1] = 1, [3] = 1, [5] = 1, [6] = 1, [7] = 1, [8] = 1, [9] = 1, [10] = 1 }
-- 처음 열 때 능력치: 내 역할에 맞춰
local DEF_STATS = {
    caster = { "SPD" }, healer = { "HEAL" }, tank = { "STA" },
    melee = { WARRIOR = { "STR" }, PALADIN = { "STR" }, SHAMAN = { "STR" }, DRUID = { "AGI" }, ROGUE = { "AGI" }, HUNTER = { "AGI" } },
    ranged = { "AGI" },
}
local function FindDB()
    local db = DB()
    if not db.find or db.find.v ~= 2 then
        local cls = Me()
        local role = MyRole and MyRole() or "caster"
        local d = DEF_STATS[role] or { "STA" }
        if d[cls] or (not d[1]) then d = d[cls] or { "STA" } end
        local st = {}
        for _, k in ipairs(d) do st[k] = true end
        db.find = { v = 2, stats = st }
    end
    return db.find
end
-- 고른 능력치 (FIND_STATS 순서)
local function FindStats()
    local f, st = FindDB(), {}
    for _, k in ipairs(FIND_STATS) do if f.stats[k] then st[#st + 1] = k end end
    return st
end
local function SrcOK(t, src)
    if not src then return true end
    local list = t[13] or {}
    if src == "w" and #list == 0 then return true end
    for _, s in ipairs(list) do
        local raid = (s[1] == "d" and s[6] == 1)
        if src == "raid" then if raid then return true end
        elseif src == "d" then if s[1] == "d" and not raid then return true end
        elseif s[1] == src then return true end
    end
    return false
end
local function SubOK(t, kind, sub)
    if not sub then return true end
    if kind == "armor" then return not ARMOR_SLOT[t[1]] or t[2] == 0 or t[2] == sub end
    if kind == "weapon" then
        if type(sub) ~= "string" then return true end
        local k, n = sub:sub(1, 1), tonumber(sub:sub(2))
        if k == "w" then return t[1] == 13 and t[3] == n end
        return t[1] == 14 and t[5] == n
    end
    if kind == "acc" then return t[1] == sub end
    return true
end
local findC = {}
local function FindRows(q)
    q = (q or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
    local f = FindDB()
    local st = FindStats()
    F.findOpen = F.findOpen or {}
    local openKey = {}
    for k, v in pairs(F.findOpen) do if v then openKey[#openKey + 1] = k end end
    table.sort(openKey)
    local key = table.concat({ q, tostring(f.src), tostring(f.kind), tostring(f.sub), tostring(f.slot), table.concat(st, ","), table.concat(openKey, ","), tostring(AS and AS.cls) }, "|")
    if findC.key == key and GetTime() - (findC.t or 0) < 3 then return findC.rows end
    local cls, cid, fac, lv = Me()
    local byT = {}
    local total = 0
    for id, t in pairs(B.items) do
        if (t[14] or 1) <= (B.phase or 1) and Fits(t, cls, cid, fac) and (not f.kind or KIND_OF[t[1]] == f.kind) and (not f.slot or t[1] == f.slot)
            and SubOK(t, f.kind, f.sub) and SrcOK(t, f.src) then
            local s2 = Stats(id).stats
            local ok = true
            for _, k in ipairs(st) do if not ((s2[k] or 0) > 0) then ok = false break end end
            if ok and q ~= "" then
                local n = GetItemInfo(id)
                if n then ok = n:lower():find(q, 1, true) ~= nil
                else ok = false; pending[id] = true; if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end end
            end
            if ok then
                byT[t[1]] = byT[t[1]] or {}
                -- 순서: 르엘 장비 점수 (내 직업 · 역할 무게로 템 전체를 봐요)
                local v = Score(id) or 0
                table.insert(byT[t[1]], { id, v, st[1] and (s2[st[1]] or 0) or 0 })
                total = total + 1
            end
        end
    end
    local rows = {}
    local names = ns.GearStatName or {}
    for ty = 1, 14 do
        local l = byT[ty]
        if l then
            table.sort(l, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] > b[1] end)
            local open = F.findOpen[ty] or f.slot ~= nil
            rows[#rows + 1] = { head = true, ty = ty, n = #l, open = open }
            local ri, r
            for j, rr in ipairs(ROWS) do if rr.type == ty then ri, r = j, rr break end end
            for i = 1, math.min(#l, open and 40 or 2) do
                local id = l[i][1]
                local row = { r = r, inv = r.inv, idx = ri, target = id, alts = {}, find = true }
                local eq = EqID(r.inv)
                if eq == id then row.status = "on" elseif InBags(id) then row.status = "bag" else row.status = "no" end
                row.blocked = Blocked(id, cls, lv)
                if st[1] then row.statText = (names[st[1]] or st[1]) .. " +" .. math.floor(l[i][3] + 0.5) end
                rows[#rows + 1] = row
            end
        end
    end
    findC = { key = key, t = (q ~= "" and 0) or GetTime(), rows = rows, n = total }
    return rows
end
-- 칸 하나 누르면 펼쳐지는 목록
function FindMenu(box, opts, multi)
    local m = F.findMenu
    if m:IsShown() and m.owner == box then m:Hide(); return end
    m.owner = box
    local w = 140
    -- { sep = true } = 가는 줄 · { head = "글자" } = 작은 제목 (못 눌러요)
    m.lines = m.lines or {}
    local y, nl = 6, 0
    for i, o in ipairs(opts) do
        local b = m.b[i]
        if b then
            b:ClearAllPoints()
            if o.sep then
                b:Hide()
                nl = nl + 1
                local t = m.lines[nl]
                if not t then t = m:CreateTexture(nil, "ARTWORK"); t:SetTexture(ns.WHITE); t:SetHeight(1); m.lines[nl] = t end
                t:SetVertexColor(1, 1, 1, 0.08); t:ClearAllPoints(); t:SetPoint("TOPLEFT", 10, -(y + 4)); t:SetPoint("RIGHT", m, "RIGHT", -10, 0); t:Show()
                y = y + 9
            else
                local head = o.head ~= nil
                b.fs:SetText(head and o.head or o[2]); w = math.max(w, (b.fs:GetStringWidth() or 60) + 40)
                b.ck:SetShown((not head and o[3]) and true or false)
                if head then
                    b.fs:SetTextColor(DIM[1], DIM[2], DIM[3]); b:SetHeight(18); b:EnableMouse(false)
                    b:SetScript("OnClick", nil)
                else
                    b.fs:SetTextColor(o[3] and C.acc[1] or C.tx[1], o[3] and C.acc[2] or C.tx[2], o[3] and C.acc[3] or C.tx[3])
                    b:SetHeight(24); b:EnableMouse(true)
                    b:SetScript("OnClick", function() o[4](); if not multi then m:Hide() end; F.scroll = 0; Refresh(); if multi and m:IsShown() then m.owner = nil; FindMenu(box, box.opts(), true) end end)
                end
                b:SetPoint("TOPLEFT", 6, -y); b:SetPoint("RIGHT", m, "RIGHT", -6, 0); b:Show()
                y = y + (head and 18 or 24)
            end
        end
    end
    for i = #opts + 1, #m.b do m.b[i]:Hide() end
    for i = nl + 1, #m.lines do m.lines[i]:Hide() end
    m:SetSize(math.max(w, box:GetWidth()), y + 6)
    m:ClearAllPoints(); m:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -4)
    m:Show()
end
local function FindPaint()
    local top = F.findTop
    if not top then return end
    local f = FindDB()
    local cls = Me()
    local names = ns.GearStatName or {}
    local function nameOf(list, v) for _, o in ipairs(list) do if o[1] == v then return o[2] end end return "전체" end
    -- 세부 칸: 종류에 따라
    local subOpts, subName = {}, nil
    if f.kind == "armor" then
        local a = ARMOR[cls] or { 1 }
        for ai = 0, 4 do if ai == 0 or a[ai] then subOpts[#subOpts + 1] = { ai > 0 and ai or nil, ARMOR_NAME[ai] } end end
    elseif f.kind == "weapon" then
        subOpts[1] = { nil, "전체" }
        local w = WEAPON[cls] or {}
        for i = 1, 9 do if w[i] then subOpts[#subOpts + 1] = { "w" .. i, WEAPON_NAME[i] } end end
        local r = RANGED[cls] or {}
        for i = 1, 8 do if r[i] then subOpts[#subOpts + 1] = { "r" .. i, RANGED_NAME[i] } end end
    elseif f.kind == "acc" then
        subOpts = { { nil, "전체" }, { 2, "목" }, { 11, "반지" }, { 12, "장신구" } }
    end
    subName = f.kind and nameOf(subOpts, f.sub) or "—"
    local st = FindStats()
    local stN = {}
    for _, k in ipairs(st) do stN[#stN + 1] = names[k] or k end
    local vals = {
        { L(nameOf(SRC_OPT, f.src)), f.src ~= nil },
        { L(nameOf(KIND_OPT, f.kind)), f.kind ~= nil },
        { L(subName), f.sub ~= nil },
        { L(f.slot and SLOT_NAME[f.slot] or "전체"), f.slot ~= nil },
        { #stN > 0 and L(table.concat(stN, " · ")) or L("상관없음"), #stN > 0 },
    }
    for i, bx in ipairs(top.boxes) do
        bx.v:SetWidth(0); bx.v:SetText(vals[i][1]); bx.ar:SetVertexColor(DIM[1], DIM[2], DIM[3], 1)
        local mw = (bx:GetWidth() or 100) - 32
        if (bx.v:GetStringWidth() or 0) > mw then bx.v:SetWidth(mw) end
        local on = vals[i][2]
        bx.v:SetTextColor(on and C.acc[1] or C.tx[1], on and C.acc[2] or C.tx[2], on and C.acc[3] or C.tx[3])
        bx.ol:SetColor(on and C.acc or { 1, 1, 1 }, on and 0.5 or 0.08)
    end
    top.boxes[1].opts = function()
        local o = {}
        for _, s in ipairs(SRC_OPT) do o[#o + 1] = { s[1], L(s[2]), f.src == s[1], function() f.src = s[1] end } end
        return o
    end
    top.boxes[2].opts = function()
        local o = {}
        for _, s in ipairs(KIND_OPT) do o[#o + 1] = { s[1], L(s[2]), f.kind == s[1], function() if f.kind ~= s[1] then f.sub = nil; if f.slot and s[1] and KIND_OF[f.slot] ~= s[1] then f.slot = nil end end; f.kind = s[1]; F.findOpen = {} end } end
        return o
    end
    top.boxes[3].opts = function()
        local o = {}
        for _, s in ipairs(subOpts) do o[#o + 1] = { s[1], L(s[2]), f.sub == s[1], function() f.sub = s[1] end } end
        return o
    end
    top.boxes[4].opts = function()
        local o = { { nil, L("전체"), f.slot == nil, function() f.slot = nil end } }
        for ty, nm in ipairs(SLOT_NAME) do
            if not f.kind or KIND_OF[ty] == f.kind then o[#o + 1] = { ty, L(nm), f.slot == ty, function() f.slot = ty; if f.kind == "acc" and f.sub and f.sub ~= ty then f.sub = nil end end } end
        end
        return o
    end
    top.boxes[5].opts = function()
        local o = { { nil, L("상관없음"), #FindStats() == 0, function() f.stats = {} end } }
        for _, k in ipairs(FIND_STATS) do o[#o + 1] = { k, L(names[k] or k), f.stats[k] and true or false, function() f.stats[k] = not f.stats[k] or nil end } end
        return o
    end
    top.boxes[3]:SetAlpha(f.kind and 1 or 0.4); top.boxes[3].off = not f.kind
    top.n:SetText(findC.n and ((L("%d개 찾음")):format(findC.n)) or "")
end

-- 찾기 머리 자리 잡기 · 높이 돌려줌
local function FindLayout(x, w)
    local ft = F.findTop
    ft:ClearAllPoints(); ft:SetPoint("TOPLEFT", x, -F.listTop); ft:SetWidth(w)
    -- 한 띠 안에 다섯 칸 (능력치 칸만 조금 넓게)
    ft.band:ClearAllPoints(); ft.band:SetPoint("TOPLEFT", 0, -34); ft.band:SetWidth(w)
    local bw = math.floor((w - 8) / 5.4)
    local x = 4
    for i, bx in ipairs(ft.boxes) do
        local bw2 = i == 5 and (w - 8 - 4 * bw) or bw
        bx:ClearAllPoints(); bx:SetWidth(bw2); bx:SetPoint("LEFT", ft.band, "LEFT", x, 0)
        if ft.seps[i] then ft.seps[i]:ClearAllPoints(); ft.seps[i]:SetPoint("CENTER", ft.band, "LEFT", x + bw2, 0) end
        x = x + bw2
    end
    FindPaint()
    ft:SetHeight(84); ft:Show()
    return 84
end

function Paint()
    if not F or not F:IsShown() then return end
    local db = DB()
    local rows = F.rowsData or {}
    for _, b in ipairs(F.rows) do b:Hide() end
    local slim = F.modelOn and ((db.view or "slot") == "slot" or db.view == "find") and true or false
    local RH = slim and 42 or ROWH
    local maxRows = math.max(1, math.floor(((F.list:GetHeight() or (H - 130)) + 6) / RH))
    local view = db.view or "slot"
    local items = {}
    if view == "find" then
        FindPaint()
        items = FindRows(F.findBox and F.findBox:GetText() or "")
        FindPaint()
    elseif view == "place" then
        F.groups = Groups(rows)
        items = F.groups
    elseif view == "dungeon" then
        items = DungeonList()
    else
        for _, row in ipairs(rows) do
            local hide = (db.hideOn and row.status == "on") or (not row.target and not row.twohand)
            if row.twohand and db.hideOn then hide = true end
            if not hide then items[#items + 1] = row end
        end
        -- 고정한 템이 맨 위
        table.sort(items, function(a, b)
            local pa, pb = a.pinned and true or false, b.pinned and true or false
            if pa ~= pb then return pa end
            return a.idx < b.idx
        end)
    end
    F.scroll = math.min(F.scroll or 0, math.max(0, #items - maxRows))
    local yy, listH = 0, (F.list:GetHeight() or (H - 130)) + 6
    local shownN = 0
    for i = 1, maxRows * 2 do
        local it = items[i + F.scroll]
        if not it then break end
        local rh = it.head and 28 or RH
        if yy + rh > listH then break end
        shownN = i
        local b = F.rows[i]
        if not b then b = MakeRow(F.list); F.rows[i] = b end
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -yy); b:SetPoint("RIGHT", F.list, "RIGHT", 0, 0)
        yy = yy + rh
        if b.slim ~= slim then b:Slim(slim, slim and 40 or (ROWH - 6)) end
        b:SetHeight(it.head and 26 or (slim and 40 or (ROWH - 6)))
        b.badge:Hide(); b.gain:SetText(""); b.chip:Hide(); b.sub:SetText(""); b.bar:Hide()
        b.slot:SetWidth(slim and 36 or 40); b.name:SetText(""); b:SetAlpha(1)
        if not slim then
            b.name:ClearAllPoints(); b.name:SetPoint("TOPLEFT", 114, -6)
            b.chip:ClearAllPoints(); b.chip:SetPoint("TOPLEFT", 114, -24)
        end
        b.art:Hide(); b.stub:Off(); b.rk1:Hide(); b.rk2:Hide(); b.tag:Hide(); b.altL:Hide(); for _, t in ipairs(b.altI) do t:Hide() end
        b.badge:ClearAllPoints(); b.badge:SetPoint("RIGHT", slim and -42 or -24, 0)
        b.gain:ClearAllPoints(); b.gain:SetPoint("RIGHT", slim and -42 or -24, 0)
        if view == "dungeon" then
            local dg = it
            local sel = F.selDung == dg.key
            b.bg:SetColor(sel and C.acc or { 1, 1, 1 }, sel and 0.16 or 0.04)
            b.st:Hide()
            -- 입장권 조각: 색 = 내 레벨에 맞나 (초록 딱 · 주황 1~2 모자람 · 빨강 멀어요 · 회색 지남)
            b.slot:SetText("")
            local plv = select(4, Me())
            -- 퀘스트 난이도 색 (한 톤 부드럽게 · 시안 B): 시작 레벨 - 내 레벨
            --   5↑ 빨강 · 3~4 주황 · ±2 노랑 · 그 아래 초록 · 너무 낮으면 회색 (와우 퀘스트와 같은 경계)
            local d = dg.lo - plv
            local gr = (GetQuestGreenRange and GetQuestGreenRange()) or (UnitQuestTrivialLevelRange and UnitQuestTrivialLevelRange("player")) or 8
            local sc = (d >= 5 and { 1, 0.36, 0.36 }) or (d >= 3 and { 1, 0.60, 0.40 }) or (d >= -2 and { 1, 0.90, 0.36 })
                or (-d <= gr and { 0.37, 0.81, 0.37 }) or { 0.60, 0.60, 0.60 }
            b.stub:Set(dg.lo, dg.hi, sc, plv)
            local out = DungeonDrops(dg.key)
            local first
            for _, l in pairs(out) do for _, x in ipairs(l) do if not first or (x.bis and not first.bis) or (x.good and not first.good) then first = x end end end
            if first then b.icon:Set(first.id) else b.icon:Hide() end
            -- 로딩 그림이 있으면 줄 뒤에 (아이콘 대신)
            local art = DungeonArt(dg.key)
            if art then
                b.art:SetTexture(art)
                b.art:SetWidth(math.floor((LW or 300) * 0.66))
                if OWN_ART[dg.key] then b.art:SetTexCoord(0, 1, 0, 1) else b.art:SetTexCoord(0.12, 1, 0.36, 0.64) end
                local okG = CreateColor and pcall(b.art.SetGradient, b.art, "HORIZONTAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 1))
                if not okG and b.art.SetGradientAlpha then pcall(b.art.SetGradientAlpha, b.art, "HORIZONTAL", 1, 1, 1, 0, 1, 1, 1, 1) end
                b.art:SetAlpha(sel and 0.9 or 0.5)
                b.art:Show()
                b.icon:Hide()
            end
            b.icon:Hide()
            b.name:ClearAllPoints(); b.name:SetPoint("TOPLEFT", 58, -7)
            b.chip:ClearAllPoints(); b.chip:SetPoint("TOPLEFT", 58, -25)
            b.name:SetText(dg.name); b.name:SetTextColor(C.tx[1], C.tx[2], C.tx[3]); b.name:SetWidth(LW - 120)
            b.chip:Set(L("드랍"), SRC_COL.d); b.sub:ClearAllPoints(); b.sub:SetPoint("LEFT", b.chip, "RIGHT", 6, 0)
            local parts = {}
            if DB().dmode == "all" then parts[#parts + 1] = (L("드랍 %d")):format(dg.nall) end
            if dg.nb > 0 then parts[#parts + 1] = "|cfff4c66aBiS " .. dg.nb .. "|r" end
            if dg.nu > 0 then parts[#parts + 1] = "|cff7fdc9a" .. (L("업 %d")):format(dg.nu) .. "|r" end
            b.sub:SetText(table.concat(parts, " · ")); b.sub:SetWidth(LW - 220)
            b.onClick = function() F.selDung = dg.key; F.dSkip = 0; F.dFocus = nil; Paint() end
            if sel then DetailDungeon(dg) end
        elseif view == "place" then
            local g = it
            local sel = F.selGroup == g.key
            b.bg:SetColor(sel and C.acc or { 1, 1, 1 }, sel and 0.16 or 0.04)
            b.st:Hide()
            b.slot:SetText(#g.rows .. L("개")); b.slot:SetTextColor((SRC_COL[g.kind] or DIM)[1], (SRC_COL[g.kind] or DIM)[2], (SRC_COL[g.kind] or DIM)[3])
            b.icon:Set(g.rows[1].target)
            b.name:SetText(g.label); b.name:SetTextColor(C.tx[1], C.tx[2], C.tx[3]); b.name:SetWidth(LW - 170)
            b.chip:Set(L(SRC_NAME[g.kind] or ""), SRC_COL[g.kind] or DIM); b.sub:ClearAllPoints(); b.sub:SetPoint("LEFT", b.chip, "RIGHT", 6, 0)
            local names = {}
            for j, row in ipairs(g.rows) do if j <= 3 then names[#names + 1] = row.r.name end end
            b.sub:SetText(table.concat(names, " · ")); b.sub:SetWidth(LW - 200)
            if g.blocked then b.badge:Set(g.blocked, RED) end
            b.onClick = function() F.selGroup = g.key; Paint() end
            if sel then DetailGroup(g) end
        elseif it.head then
            -- 찾기: 부위 제목 줄 (누르면 펼치기 · 접기)
            b.bg:SetColor({ 1, 1, 1 }, 0); b.bar:Hide(); b.tryB:Hide(); b.st:Hide(); b.icon:Hide()
            b.slot:SetWidth(300); b.slot:SetText("|cfff2b3c2" .. L(SLOT_NAME[it.ty] or "") .. "|r  " .. (L("%d개")):format(it.n)); b.slot:SetTextColor(DIM[1], DIM[2], DIM[3])
            b.name:SetText("")
            if it.n > 2 then b.gain:SetText(it.open and L("접기 ‹") or L("더 보기 ›")); b.gain:SetTextColor(DIM[1], DIM[2], DIM[3]) end
            b.onClick = function() if it.n > 2 then F.findOpen[it.ty] = not it.open or nil; Paint() end end
        else
            local row = it
            if slim then b.slot:SetWidth(36) end
            local sel
            if row.find then sel = F.selFind == row.target else sel = F.sel == row.idx end
            if slim then
                b.bg:SetColor(row.pinned and GOLD or { 1, 1, 1 }, sel and 0.07 or (row.pinned and 0.06 or 0))
                b.bar:SetShown(sel)
                local tb = b.tryB
                tb.bg:SetVertexColor(sel and C.acc[1] or 1, sel and C.acc[2] or 1, sel and C.acc[3] or 1, sel and 1 or 0.07)
                if sel then tb.ic:SetVertexColor(0.16, 0.08, 0.09, 1) else tb.ic:SetVertexColor(DIM[1], DIM[2], DIM[3], 1) end
                tb:SetShown(row.target ~= nil)
                tb:SetScript("OnClick", function() if row.find then F.selFind = row.target else F.sel = row.idx end; if DB().look ~= "try" then DB().look = "try" end; Paint() end)
            elseif row.pinned then b.bg:SetColor(GOLD, sel and 0.22 or 0.12)
            else b.bg:SetColor(sel and C.acc or { 1, 1, 1 }, sel and 0.16 or (i % 2 == 0 and 0.02 or 0.045)) end
            if not slim then b.st:Show() end; b.st:SetState(row.status)
            b.slot:SetText(row.find and "" or L(row.r.name)); b.slot:SetTextColor(DIM[1], DIM[2], DIM[3])
            if row.target then
                local n, q = ItemName(row.target)
                b.icon:Set(row.target)
                -- 지금 낀 템: 초록 체크 + 줄 살짝 흐리게 (남은 칸이 눈에 띄게)
                if row.status == "on" and not AS then b.icon:Done(true); if not sel then b:SetAlpha(0.55) end end
                local qc = QColor(q)
                b.name:SetText((row.pinned and "|cfff4c66a★|r " or "") .. n); b.name:SetTextColor(qc[1], qc[2], qc[3]); b.name:SetWidth((F.listW or LW) - 200)
                local s = MainSource(It(row.target), select(3, Me()))
                local sxr = row.sfx and B.sfx and B.sfx[row.target .. ":" .. row.sfx]
                local subT = sxr and ((L("%s 속성만 · 월드 드랍 · 경매장")):format(sxr[2])) or SourceLine(s)
                if slim then
                    b.sub:ClearAllPoints(); b.sub:SetPoint("TOPLEFT", 88, -21)
                    b.sub:SetText((row.statText and ("|cfff2b3c2" .. row.statText .. "|r · ") or "") .. L(SRC_NAME[s and s[1] or "x"] or "") .. " · " .. subT); b.sub:SetWidth((F.listW or LW) - 200)
                else
                    b.chip:Set(L(SRC_NAME[s and s[1] or "x"] or ""), SRC_COL[s and s[1] or "x"] or DIM)
                    b.sub:ClearAllPoints(); b.sub:SetPoint("LEFT", b.chip, "RIGHT", 6, 0)
                    b.sub:SetText(subT); b.sub:SetWidth((F.listW or LW) - 220 - (b.chip:GetWidth() or 30))
                end
                if row.blocked then b.badge:Set(row.blocked, RED)
                elseif row.status == "bag" then b.gain:SetText(L("가방에 있어요")); b.gain:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
                elseif row.already then b.gain:SetText(L("지금 게 좋아요")); b.gain:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
                elseif row.status ~= "on" then
                    local g = Gain(row.target, row.inv, row.sfx)
                    if g then b.gain:SetText(Pct(g)); b.gain:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
                    else b.gain:SetText(L("빈 칸")); b.gain:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end
                end
                if row.find then
                    -- [★ 1순위] [+ 대체] · 이미 들어간 템은 금색 표시
                    local _, k = MineRank(row.target)
                    local r1, r2 = b.rk1, b.rk2
                    r2:ClearAllPoints(); r2:SetPoint("RIGHT", b, "RIGHT", slim and -40 or -22, 0)
                    if not sel then
                        -- 고른 줄에만 단추 · 나머지는 꼬리표만
                        r1 = nil
                    elseif k then
                        r1:Set(k == 1 and L("★ 1순위") or (L("대체 %d")):format(k), true, k == 1 and GOLD or { 0.55, 0.44, 0.25 })
                        r1:ClearAllPoints(); r1:SetPoint("RIGHT", r2, "RIGHT", 0, 0); r1:Show()
                        r1:SetScript("OnClick", function() MineDrop(row.target) end)
                    else
                        r1:Set(L("★ 1순위"), false); r1.fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
                        r2:Set(L("+ 대체"), false); r2.fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
                        r1:ClearAllPoints(); r1:SetPoint("RIGHT", r2, "LEFT", -4, 0); r1:Show(); r2:Show()
                        r1:SetScript("OnClick", function() MineAdd(row.target, true) end)
                        r2:SetScript("OnClick", function() MineAdd(row.target, false) end)
                    end
                    if r1 then
                        b.badge:ClearAllPoints(); b.badge:SetPoint("RIGHT", r1, "LEFT", -8, 0)
                        b.gain:ClearAllPoints(); b.gain:SetPoint("RIGHT", r1, "LEFT", -8, 0)
                    end
                    local nw = (F.listW or LW) - (r1 and 330 or 230) - (k and 60 or 0)
                    b.name:SetWidth(nw); b.sub:SetWidth((F.listW or LW) - (r1 and 330 or 230))
                    if k then
                        -- 넣은 템: 이름 옆 금색 꼬리표
                        b.tag:Set(k == 1 and L("★ 1순위") or (L("대체 %d")):format(k), GOLD, k == 1)
                        b.tag:ClearAllPoints(); b.tag:SetPoint("LEFT", b.name, "LEFT", math.min(b.name:GetStringWidth() or 0, nw) + 6, 0)
                    end
                elseif row.mineAlts and #row.mineAlts > 0 then
                    -- 내 세트: 대체 아이콘
                    for k = 1, 3 do
                        local a = row.mineAlts[k]
                        if a then b.altI[k]:SetTexture(ItemIcon(a)); b.altI[k]:Show() end
                    end
                    b.altL:Show()
                    b.altI[1]:ClearAllPoints(); b.altI[1]:SetPoint("RIGHT", b, "RIGHT", slim and -100 or -84, 0)
                    b.name:SetWidth((F.listW or LW) - 300)
                end
            elseif row.mine and not row.twohand then
                b.icon:Hide(); b.name:SetText(L("비어 있어요") .. "  |cfff2b3c2+ " .. L("찾기에서 고르기") .. "|r"); b.name:SetTextColor(DIM[1], DIM[2], DIM[3])
            else
                b.icon:Hide(); b.name:SetText(row.twohand and L("양손 무기라 비워요") or L("추천 없음")); b.name:SetTextColor(DIM[1], DIM[2], DIM[3])
            end
            b.onClick = function()
                if row.mine and not row.target and not row.twohand then
                    -- 빈 칸 → 찾기 탭 그 부위로
                    local f = FindDB(); f.slot = row.r.type; f.kind = nil; f.sub = nil
                    DB().view = "find"; F.selFind = nil; F.scroll = 0; Refresh(); return
                end
                if row.find then F.selFind = row.target else F.sel = row.idx end; Paint()
            end
            if sel then DetailItem(row) end
        end
        b:Show()
    end
    local hidden = 0
    if view == "slot" then for _, row in ipairs(rows) do if row.status == "on" and row.target and db.hideOn then hidden = hidden + 1 end end end
    F.more:SetText((#items > maxRows and (L("휠로 더 보기 · ") ) or "") .. (hidden > 0 and (L("낀 것 %d개는 숨겼어요")):format(hidden) or ""))
    -- 고른 게 없으면 첫 줄
    if view == "dungeon" then
        local ok2 = false
        for _, dg in ipairs(items) do if dg.key == F.selDung then ok2 = true end end
        if not ok2 then
            -- 처음 열 때: 지금 내 레벨에 맞는 첫 던전을 골라서 그 줄이 보이게 내려가요
            local pick, pi = items[1], 1
            for i, dg in ipairs(items) do if dg.away == 0 then pick, pi = dg, i break end end
            if pick then
                F.selDung = pick.key
                F.scroll = math.max(0, pi - 2)
                return Paint()
            else DetailReset(F.D); F.D.empty:SetText(L("던전 드랍 정보가 없어요")); F.D.empty:Show() end
        end
    elseif view == "place" then
        if not F.selGroup or not (function() for _, g in ipairs(items) do if g.key == F.selGroup then return true end end end)() then
            if items[1] then F.selGroup = items[1].key; return Paint() else DetailReset(F.D); F.D.empty:SetText(L("남은 BiS가 없어요!")); F.D.empty:Show() end
        end
    elseif view == "find" then
        local ok3 = false
        local first
        for _, row in ipairs(items) do if not row.head then first = first or row; if row.target == F.selFind then ok3 = true end end end
        if not ok3 then
            if first then F.selFind = first.target; return Paint() else F.lookRow = nil; DetailReset(F.D); F.D.empty:SetText(L("맞는 템이 없어요 · 조건을 줄여 보세요")); F.D.empty:Show() end
        end
    else
        local found = false
        for _, row in ipairs(items) do if row.idx == F.sel then found = true end end
        if not found then
            if items[1] then F.sel = items[1].idx; return Paint() else DetailReset(F.D); F.D.empty:SetText(L("다 모았어요!")); F.D.empty:Show() end
        end
    end
    if F.M and F.M:IsShown() then F.M:Update() end
end

function Refresh()
    if not F or not F:IsShown() then return end
    B = B or ns.BiSData
    if not B then return end
    wipe(eqCache); wipe(candCache)
    local db = DB()
    local rows, set, sets, mode = BuildRows(db)
    F.rowsData, F.mode = rows, mode
    local cls, _, _, lv = Me()
    local role = MyRole()
    local rname = L((ns.GearRoleName and ns.GearRoleName[role]) or role)
    do
        local cc = type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[cls]
        local col = (cc and type(cc.r) == "number") and { cc.r, cc.g, cc.b } or C.acc
        local ic = CLS_ICON[cls]
        local s0 = set or (sets[1] and B.sets[sets[1]])
        local sp = SpecIcon(cls, role, s0 and s0[3])
        F.badge:Hide(); F.badgeBg:Hide()
        if sp then
            -- 큰 원 = 특성 아이콘 · 오른쪽 아래 작은 원 = 직업 아이콘
            F.logo:SetTexture(sp); F.logo:SetSize(28, 28); F.logo:SetPoint("TOPLEFT", 16, -13); F.logoRing:Show()
            if ic then F.badge:SetTexture(ns.MEDIA .. ic); F.badge:Show(); F.badgeBg:Show() end
        elseif ic then F.logo:SetTexture(ns.MEDIA .. ic); F.logo:SetSize(28, 28); F.logo:SetPoint("TOPLEFT", 16, -13); F.logoRing:Show()
        else F.logo:SetTexture(ns.MEDIA .. "icon"); F.logo:SetSize(30, 30); F.logo:SetPoint("TOPLEFT", 14, -12); F.logoRing:Hide() end
        local tc = AS and GOLD or col
        F.logoRing:SetVertexColor(tc[1], tc[2], tc[3], 1)
        F.who:SetText(AS and (L("보는 중") .. " · " .. ClassName(AS.cls) .. " · " .. rname) or (ClassName(cls) .. " · " .. rname))
        F.who:SetTextColor(tc[1], tc[2], tc[3])
        F.whoP.bg:SetColor(tc, AS and 0.18 or 0.16)
        F.whoP.ar:SetVertexColor(tc[1], tc[2], tc[3], 1)
        F.whoP:SetWidth((F.who:GetStringWidth() or 80) + 30)
        F.asBar:SetShown(AS ~= nil); F.asX:SetShown(AS ~= nil)
        F.tabLv:ClearAllPoints(); F.tabLv:SetPoint("TOPLEFT", math.max(190, 49 + F.whoP:GetWidth() + 24), -11)
    end
    F.tabLv:Set(L("능력치 추천"), L("WoWSims 세트 없음 · 르엘 장비 무게로 골라요"), AS and GOLD or nil, false)
    F.tabLv:Hide()
    F.tabSet:ClearAllPoints(); F.tabSet:SetPoint("TOPLEFT", F.tabLv, "TOPLEFT", 0, 0)
    F.asX:ClearAllPoints(); F.asX:SetPoint("LEFT", F.tabSet, "RIGHT", 10, 0)
    local mine = ActiveMine()
    if mine then
        F.setName = mine.name
        F.tabSet:Set("★ " .. mine.name, (L("내 세트 · 1순위 %d칸 · 누르면 바꾸기")):format(MineCount(mine)), GOLD, true); F.tabSet:Show()
    elseif #sets == 0 then
        F.setName = nil
        F.tabSet:Set(L("능력치 추천"), L("WoWSims 세트 없음 · 누르면 내 세트 만들기"), AS and GOLD or nil, true); F.tabSet:Show()
    elseif #sets > 0 then
        local s = set or B.sets[sets[1]]
        F.setName = L(s[3])
        F.tabSet:Set(L(s[3]) .. (s[5] == 1 and L(" · 검증 중") or ""),
            #sets > 1 and (L("WoWSims 세트 %d개 · 누르면 바꾸기")):format(#sets) or L("WoWSims 세트 · 누르면 내 세트 만들기"), AS and GOLD or nil, true); F.tabSet:Show()
    end
    if db.view == "place" then db.view = "slot" end
    F.viewSlot:Set(L("칸별"), (db.view or "slot") == "slot"); F.viewPlace:Set(L("찾기"), db.view == "find"); F.viewDung:Set(L("던전"), db.view == "dungeon")
    local inD = db.view == "dungeon"
    F.dGood:Set(L("노릴 템"), db.dmode ~= "all"); F.dAll:Set(L("전체 드랍"), db.dmode == "all")
    -- 거르기 줄은 던전 보기에만 · 나머지는 그 줄을 빼고 목록을 위로
    F.dGood:SetShown(inD); F.dAll:SetShown(inD); F.note:Hide(); F.line:SetShown(inD)
    F.search:SetShown(inD); F.eye:SetShown((db.view or "slot") == "slot")
    F.tgBlk:ClearAllPoints(); F.tgBlk:SetPoint("LEFT", F.search, "RIGHT", 14, 0); F.tgBlk:SetShown(inD and db.dmode == "all")
    F.listTop = inD and 94 or 62
    -- 칸별 보기 + 캐릭터 켬 = 시안 CB (왼쪽 캐릭터 · 오른쪽 넓은 목록 · 아래 요약 띠)
    local inF = db.view == "find"
    local modelOn = ((db.view or "slot") == "slot" or inF) and db.model ~= false
    F.modelOn = modelOn
    F.list:ClearAllPoints()
    if modelOn then
        local lx = 14 + MW + 14
        F.listW = W - lx - 14
        local fh = 0
        if inF then
            fh = FindLayout(lx, F.listW)
        else
            F.findTop:Hide(); F.findMenu:Hide()
        end
        F.list:SetPoint("TOPLEFT", lx, -F.listTop - fh); F.list:SetSize(F.listW, H - F.listTop - fh - 16 - 60)
        F.sum:ClearAllPoints(); F.sum:SetPoint("BOTTOMLEFT", lx, 16); F.sum:SetPoint("BOTTOMRIGHT", -14, 16)
        F.sum:Show(); F.mTab:Hide(); F.more:Hide()
        if not F.M:IsShown() then F.M:Show() end
        -- 캐릭터 판 안에서 캐릭터 ↔ 자세히 (자세히 = 원래 상세 칸을 판 안으로)
        local det = db.mpane == "det"
        F.M:Tabs(det and "det" or "char")
        for _, w in ipairs(F.M.charOnly) do w:SetShown(not det) end
        local D = F.D
        if det then
            D:SetParent(F.M); D.inPane = true
            D:ClearAllPoints(); D:SetPoint("TOPLEFT", F.M, "TOPLEFT", 0, -46); D:SetPoint("BOTTOMRIGHT", F.M, "BOTTOMRIGHT", 0, 0)
            D:SetFrameLevel(F.M:GetFrameLevel() + 4)
            D.name:SetWidth(MW - 170)
            D:Show()
        else
            D:Hide()
        end
    else
        F.listW = LW
        local fh = 0
        if inF then fh = FindLayout(14, LW) else F.findTop:Hide(); F.findMenu:Hide() end
        F.list:SetPoint("TOPLEFT", 14, -F.listTop - fh); F.list:SetSize(LW, H - 36 - F.listTop - fh)
        F.M:Hide(); F.sum:Hide(); F.more:Show()
        F.mTab:SetShown((db.view or "slot") == "slot" or inF)
        local D = F.D
        if D.inPane then D:SetParent(F); D.inPane = nil; D:SetFrameLevel(F:GetFrameLevel() + 2); D.name:SetWidth(330) end
        D:ClearAllPoints(); D:SetPoint("TOPLEFT", LW + 26, -F.listTop); D:SetPoint("BOTTOMRIGHT", -14, 34)
        D:Show()
    end
    wipe(dropCache)
    local total, on, bag = 0, 0, 0
    for _, r in ipairs(rows) do
        if r.target then total = total + 1; if r.status == "on" then on = on + 1 elseif r.status == "bag" then bag = bag + 1 end end
    end
    F.prog:SetText((L("%d / %d 완성")):format(on, total)); F.progBag:SetText(bag > 0 and (L("+ 가방에 %d개")):format(bag) or "")
    if AS then F.prog:SetText(L("다른 직업 보기")); F.progBag:SetText("") end
    local w = 180
    F.pb.fill:SetWidth(math.max(0.01, total > 0 and w * on / total or 0)); F.pb.bag:SetWidth(math.max(0.01, total > 0 and w * bag / total or 0))
    F.eye:Paint(); F.tgBlk:Paint()
    if mode == "set" then
        F.note:SetText(set and set[5] == 1 and L("WoWSims 에서 아직 검증 중인 세트예요") or L("WoWSims Forever 시뮬 세트 · 60레벨 기준"))
    else
        F.note:SetText(#sets == 0 and L("이 역할은 WoWSims 세트가 아직 없어요 · 르엘 장비 무게로 고른 60레벨 추천") or L("르엘 장비 무게로 고른 60레벨 추천"))
    end
    Paint()
end

----------------------------------------------------------------------
-- 열기 · 캐릭터 창 단추 · BiS 얻으면 토끼 알림
----------------------------------------------------------------------
function ns.BiSToggle()
    B = B or ns.BiSData
    if not F then Build() end
    if F:IsShown() then F:Hide() else F:Show() end
end
SLASH_LEELBIS1 = "/르엘bis"; SLASH_LEELBIS2 = "/leelbis"; SLASH_LEELBIS3 = "/르엘BIS"
SlashCmdList.LEELBIS = function() ns.BiSToggle() end

local function CharButton()
    local cf = _G.PaperDollFrame or _G.CharacterFrame
    if not cf or _G.LeelUI_BiSButton then return end
    local b = CreateFrame("Button", "LeelUI_BiSButton", cf); b:SetSize(46, 20)
    -- 아래 무기 칸 줄 오른쪽 끝 (탄약 칸이 있으면 그 옆)
    local anchor = _G.CharacterAmmoSlot or _G.CharacterRangedSlot
    if anchor then b:SetPoint("LEFT", anchor, "RIGHT", 10, 0) else b:SetPoint("TOPRIGHT", cf, "TOPRIGHT", -44, -50) end
    b:SetFrameLevel(cf:GetFrameLevel() + 20)
    b.bg = ns.RoundRect(b, 10, C.acc, "BACKGROUND", 0, 0)
    b.fs = ns.Font(b, 11.5, { 0.11, 0.08, 0.09 }); b.fs:SetShadowColor(0, 0, 0, 0); b.fs:SetPoint("CENTER"); b.fs:SetText("BiS")
    b:SetScript("OnClick", function() ns.BiSToggle() end)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(L("르엘 BiS")); GameTooltip:AddLine(L("칸마다 제일 좋은 템 · 얻는 곳"), 1, 1, 1); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local toast
local function Toast(id)
    if not toast then
        toast = CreateFrame("Frame", nil, UIParent); toast:SetSize(360, 56); toast:SetPoint("TOP", 0, -150); toast:SetFrameStrata("DIALOG")
        toast.bg = ns.RoundRect(toast, 28, { 1, 0.953, 0.965 }, "BACKGROUND", 0, 0)
        toast.ic = toast:CreateTexture(nil, "ARTWORK"); toast.ic:SetTexture(ns.MEDIA .. "icon"); toast.ic:SetSize(34, 34); toast.ic:SetPoint("LEFT", 14, 0)
        toast.t = ns.Font(toast, 13.5, { 0.11, 0.08, 0.09 }); toast.t:SetShadowColor(0, 0, 0, 0); toast.t:SetPoint("TOPLEFT", 58, -11)
        toast.s = ns.Font(toast, 11, { 0.54, 0.42, 0.44 }); toast.s:SetShadowColor(0, 0, 0, 0); toast.s:SetPoint("TOPLEFT", 58, -31)
        toast:Hide()
    end
    local n = GetItemInfo(id) or "BiS"
    toast.t:SetText(L("BiS 얻었다! ") .. n)
    toast.s:SetText(L("르엘 BiS 에서 다음 칸을 확인해 봐"))
    toast:SetAlpha(1); toast:Show()
    toast.t0 = GetTime()
    toast:SetScript("OnUpdate", function(self)
        local e = GetTime() - self.t0
        if e > 4 then self:SetAlpha(math.max(0, 1 - (e - 4))) end
        if e > 5 then self:Hide(); self:SetScript("OnUpdate", nil) end
    end)
end
-- 세트 목표 · 고정한 템이 처음 손에 들어오면 알림
local owned
local function CheckOwned()
    B = B or ns.BiSData
    if not B then return end
    local db = DB()
    local cls = select(2, UnitClass("player")); local role = (ns.GearRole and ns.GearRole()) or "melee"
    local sets = SetsFor(cls, role)
    local set = B.sets[sets[PickedSet(db, cls, role)] or sets[1] or 0]
    local want = {}
    if set then for _, id in pairs(set[6]) do want[id] = true end end
    for _, id in pairs(db.pins or {}) do want[id] = true end
    local now = {}
    -- 가방은 한 번만 훑어요 (전에는 찾는 템마다 가방 전체를 처음부터 다시 봤어요)
    local get = C_Container and C_Container.GetContainerItemID or GetContainerItemID
    local num = C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
    if get and num then
        for bag = 0, 4 do for s = 1, num(bag) or 0 do local id = get(bag, s); if id and want[id] then now[id] = true end end end
    end
    for inv = 1, 18 do local id = EqID(inv); if id and want[id] then now[id] = true end end
    if owned then
        for id in pairs(now) do
            if not owned[id] then Toast(id) end
        end
    end
    owned = now
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("SKILL_LINES_CHANGED")
local pendT
ev:SetScript("OnEvent", function(_, e, a)
    if e == "PLAYER_LOGIN" then
        B = ns.BiSData
        if _G.CharacterFrame then _G.CharacterFrame:HookScript("OnShow", CharButton) end
        C_Timer.After(5, CheckOwned)
        return
    end
    if e == "GET_ITEM_INFO_RECEIVED" then
        if a and pending[a] then
            pending[a] = nil
            if not pendT then pendT = true; C_Timer.After(0.3, function() pendT = nil; Paint() end) end
        end
        return
    end
    if e == "SKILL_LINES_CHANGED" then profs = nil end
    if e == "PLAYER_LEVEL_UP" then wipe(candCache) end
    -- 무거운 일은 전투 중엔 미뤘다가 끝나면 한 번 · 평소엔 0.5초 모아서 한 번 (줍기 연타에 "실행 시간 초과" 막기)
    if e == "PLAYER_REGEN_ENABLED" then ev:UnregisterEvent("PLAYER_REGEN_ENABLED") end
    if InCombatLockdown() then ev:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
    if ev.later then return end
    ev.later = true
    C_Timer.After(0.5, function()
        ev.later = nil
        if InCombatLockdown() then ev:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
        ns.Timed("내 BiS 확인", CheckOwned)
        if F and F:IsShown() then Refresh() end
    end)
end)

----------------------------------------------------------------------
-- 미니맵 아래 줄 별 단추 (B안): 가방에 지금보다 좋은 템이 있으면 초록 점
----------------------------------------------------------------------
local mmBtn
local bagUp = {}
-- 가방 훑기: 템마다 판정은 한 번만 (기억) · 한 프레임에 몇 개씩 나눠서 · 전투 중엔 안 해요
local judged = {}         -- link → 판정 결과 (장비 · 레벨 · 역할이 바뀌면 비움)
local scanCo, scanF
local function ScanStep()
    wipe(bagUp)
    if not ns.GearJudge then return end
    local get = C_Container and C_Container.GetContainerItemLink or GetContainerItemLink
    local num = C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
    if not (get and num) then return end
    local seen = {}
    for bag = 0, 4 do
        for sl = 1, num(bag) or 0 do
            local link = get(bag, sl)
            if link and not seen[link] then
                seen[link] = true
                local _, _, _, loc = GetItemInfoInstant(link)
                if loc and loc ~= "" and loc ~= "INVTYPE_BAG" and loc ~= "INVTYPE_AMMO" and loc ~= "INVTYPE_QUIVER" and loc ~= "INVTYPE_NON_EQUIP_IGNORE" then
                    local res = judged[link]
                    if res == nil then
                        local ok, r = pcall(ns.GearJudge, link)
                        res = ok and r or false
                        judged[link] = res
                        coroutine.yield()      -- 한 프레임에 하나씩
                    end
                    if res and (res.kind == "up" or res.kind == "empty") then
                        local pct = (res.kind == "up" and res.cur and res.cur > 0) and (res.diff / res.cur * 100) or nil
                        bagUp[#bagUp + 1] = { link = link, slot = res.slot and ns.GearSlotName and ns.GearSlotName[res.slot] or "", pct = pct, empty = res.kind == "empty" }
                    end
                end
            end
        end
    end
    table.sort(bagUp, function(a, b) return (a.empty and 999 or a.pct or 0) > (b.empty and 999 or b.pct or 0) end)
end
local function ScanBags(done)
    scanCo = coroutine.create(ScanStep)
    if not scanF then scanF = CreateFrame("Frame") end
    scanF:SetScript("OnUpdate", function(self)
        if InCombatLockdown() then return end
        local ok = ns.Timed("가방 템 비교", coroutine.resume, scanCo)
        if not ok or coroutine.status(scanCo) == "dead" then
            self:SetScript("OnUpdate", nil)
            if done then done() end
        end
    end)
end
local function PaintMM()
    if not mmBtn then return end
    mmBtn.dot:SetShown(#bagUp > 0)
end
function ns.BiSMinimapButton()
    if mmBtn then return mmBtn end
    local b = CreateFrame("Button", "LeelUI_BiSMinimap", Minimap)
    b:SetSize(22, 22)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    -- 르엘 던전 창을 여는 단추라 던전 아이콘 (끄면 예전 BiS 아이콘)
    local dIcon = ns.DungeonHubOn and ns.DungeonHubOn()
    b.icon = b:CreateTexture(nil, "OVERLAY"); b.icon:SetTexture(ns.MEDIA .. (dIcon and "hb_dungeon" or "li_bis")); b.icon:SetSize(17, 17); b.icon:SetPoint("CENTER")
    b.icon:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 1)
    b.dot = b:CreateTexture(nil, "OVERLAY", nil, 2); b.dot:SetTexture(ns.MEDIA .. "circle"); b.dot:SetSize(7, 7); b.dot:SetPoint("CENTER", b, "CENTER", 7, 6)
    b.dot:SetVertexColor(GREEN[1], GREEN[2], GREEN[3], 1)
    b.rim = b:CreateTexture(nil, "OVERLAY", nil, 1); b.rim:SetTexture(ns.MEDIA .. "circle"); b.rim:SetSize(10, 10); b.rim:SetPoint("CENTER", b.dot, "CENTER")
    b.rim:SetVertexColor(0.125, 0.094, 0.086, 1)
    b.dot:HookScript("OnShow", function() b.rim:Show() end); b.dot:HookScript("OnHide", function() b.rim:Hide() end)
    b.dot:Hide(); b.rim:Hide()
    b:SetScript("OnClick", function(_, btn)
        -- 르엘 던전 창이 켜져 있으면: 왼쪽 = 르엘 던전 (지금 상황에 맞는 탭) · 오른쪽 = 내 BiS
        if ns.DungeonToggle and ns.DungeonHubOn and ns.DungeonHubOn() then
            if btn == "RightButton" then ns.DungeonToggle("bis") else ns.DungeonToggle() end
            return
        end
        ns.BiSToggle()
    end)
    b:SetScript("OnEnter", function(self)
        local hi = C.accHi or C.acc
        self.icon:SetVertexColor(hi[1], hi[2], hi[3], 1)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        local hubOn = ns.DungeonHubOn and ns.DungeonHubOn()
        GameTooltip:SetText(hubOn and L("르엘 던전") or L("르엘 BiS"), C.acc[1], C.acc[2], C.acc[3])
        if #bagUp > 0 then
            GameTooltip:AddLine((L("▲ 가방에 더 좋은 템 %d개")):format(#bagUp), GREEN[1], GREEN[2], GREEN[3])
            for i, u in ipairs(bagUp) do
                if i > 3 then break end
                local right = u.empty and L("빈 칸") or Pct(u.pct)
                GameTooltip:AddDoubleLine(u.link .. "  |cffa8928f" .. u.slot .. "|r", right, 1, 1, 1, GREEN[1], GREEN[2], GREEN[3])
            end
        else
            GameTooltip:AddLine(L("가방에 지금보다 좋은 템은 없어요"), 0.66, 0.57, 0.56)
        end
        local pins = DB().pins or {}
        local first = true
        for ri, id in pairs(pins) do
            if first then GameTooltip:AddLine(" "); first = false end
            local r = ROWS[ri]
            GameTooltip:AddDoubleLine("|cfff4c66a★|r " .. (ItemName(id)), r and L(r.name) or "", 1, 1, 1, 0.66, 0.57, 0.56)
        end
        if hubOn then GameTooltip:AddLine(L("왼쪽 클릭 = 르엘 던전 · 오른쪽 클릭 = 내 BiS"), 0.55, 0.48, 0.47)
        else GameTooltip:AddLine(L("누르면 열기"), 0.55, 0.48, 0.47) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self.icon:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 1); GameTooltip:Hide() end)
    mmBtn = b
    C_Timer.After(3, function() ScanBags(PaintMM) end)
    return b
end
local scanT
local function ScanLater()
    if scanT then return end
    scanT = true
    C_Timer.After(0.6, function() scanT = nil; ScanBags(PaintMM) end)
end
local ev2 = CreateFrame("Frame")
ev2:RegisterEvent("BAG_UPDATE_DELAYED"); ev2:RegisterEvent("PLAYER_EQUIPMENT_CHANGED"); ev2:RegisterEvent("PLAYER_LEVEL_UP")
ev2:SetScript("OnEvent", function(_, e)
    if e ~= "BAG_UPDATE_DELAYED" then wipe(judged) end
    if mmBtn then ScanLater() end
end)

----------------------------------------------------------------------
-- 채팅 [르엘 BiS: 이름] → 금빛 링크 · 누르면 보낸 사람에게 애드온 귓말로 세트를 받아요
----------------------------------------------------------------------
do
    local PREFIX = "LeelBiS"
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
    local TAGS = { "%[르엘 BiS: ([^%]|]+)%]", "%[Leel BiS: ([^%]|]+)%]" }
    local function Me0() return UnitName("player") end
    local function Filter(_, event, msg, author, ...)
        if type(msg) ~= "string" or not msg:find("BiS: ", 1, true) then return false end
        local who = event == "CHAT_MSG_WHISPER_INFORM" and Me0() or (Ambiguate and Ambiguate(author or "", "none") or author or "")
        local hit = false
        for _, tag in ipairs(TAGS) do
            msg = msg:gsub(tag, function(name)
                hit = true
                return "|Hgarrmission:leelbis|h|cfff4c66a[★ " .. L("르엘 BiS") .. ": " .. name .. " - " .. who .. "]|r|h"
            end)
        end
        if not hit then return false end
        return false, msg, author, ...
    end
    if ChatFrame_AddMessageEventFilter then
        for _, e in ipairs({ "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
            "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_CHANNEL", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER" }) do
            ChatFrame_AddMessageEventFilter(e, Filter)
        end
    end
    -- 이름으로 내 세트 찾기 (모든 직업)
    local function FindNamed(name)
        local d = DB()
        for cls, l in pairs(d.mysets or {}) do
            for _, set in ipairs(l) do if SafeName(set.name) == name then return set, cls end end
        end
    end
    local function Tell(msg) print("|cfff2b3c2[" .. L("르엘 BiS") .. "]|r " .. msg) end
    if hooksecurefunc and SetItemRef then
        hooksecurefunc("SetItemRef", function(link, text)
            if link ~= "garrmission:leelbis" or type(text) ~= "string" then return end
            local name, who = text:match("%[★ [^:]+: (.+) %- ([^%]]+)%]")
            if not name then return end
            if who == Me0() then
                local set, cls = FindNamed(name)
                if set then XDialog("import", Encode(set, cls)) end
                return
            end
            if C_ChatInfo and C_ChatInfo.SendAddonMessage then
                C_ChatInfo.SendAddonMessage(PREFIX, "REQ\t" .. name, "WHISPER", who)
                Tell((L("%s 님에게 \"%s\" 세트를 받는 중…")):format(who, name))
            end
        end)
    end
    local inbox = {}
    local cf = CreateFrame("Frame")
    cf:RegisterEvent("CHAT_MSG_ADDON")
    cf:SetScript("OnEvent", function(_, _, prefix, msg, _, sender)
        if prefix ~= PREFIX or type(msg) ~= "string" then return end
        local kind, a, b, c = strsplit("\t", msg, 4)
        if kind == "REQ" then
            -- 누가 내 세트를 달래요: 글자로 나눠 보내기
            local set, cls = FindNamed(a or "")
            if not set then C_ChatInfo.SendAddonMessage(PREFIX, "NO\t" .. (a or ""), "WHISPER", sender); return end
            local code = Encode(set, cls)
            local n = math.ceil(#code / 200)
            for i = 1, n do C_ChatInfo.SendAddonMessage(PREFIX, "D\t" .. i .. "\t" .. n .. "\t" .. code:sub((i - 1) * 200 + 1, i * 200), "WHISPER", sender) end
        elseif kind == "D" then
            local i, n = tonumber(a), tonumber(b)
            if not (i and n and c) then return end
            local box = inbox[sender] or {}
            inbox[sender] = box
            box[i] = c
            local done = true
            for k = 1, n do if not box[k] then done = false break end end
            if done then
                local code = table.concat(box, "", 1, n)
                inbox[sender] = nil
                XDialog("import", code)
            end
        elseif kind == "NO" then
            Tell((L("%s 님에게 \"%s\" 세트가 없어요 (이름이 바뀌었거나 지웠어요)")):format(Ambiguate and Ambiguate(sender, "none") or sender, a or ""))
        end
    end)
end

ns._BiSTest = { Encode = Encode, Decode = Decode, XDialog = function(...) return XDialog(...) end, BuildRows = BuildRows, Groups = Groups, Score = Score, SourceLine = SourceLine, MainSource = MainSource, Blocked = Blocked }

-- /르엘던전목록 : 게임 파티 찾기의 던전 목록(이름 · 레벨)을 저장해요 (르엘 BiS 목록과 맞춰 보기용)
--   치고 나서 /reload 하면 SavedVariables 에 남아요
SLASH_LEELLFGDUMP1 = "/르엘던전목록"
SlashCmdList.LEELLFGDUMP = function()
    local L2 = C_LFGList
    if not (L2 and L2.GetAvailableCategories and L2.GetAvailableActivities) then print("|cfff2b3c2[르엘 BiS]|r 파티 찾기 정보를 못 읽어요.") return end
    local out, n = {}, 0
    local okC, cats = pcall(L2.GetAvailableCategories)
    for _, cat in ipairs(okC and cats or {}) do
        local ci = L2.GetLfgCategoryInfo and select(2, pcall(L2.GetLfgCategoryInfo, cat))
        local okA, acts = pcall(L2.GetAvailableActivities, cat)
        for _, id in ipairs(okA and acts or {}) do
            local okI, a = pcall(L2.GetActivityInfoTable, id)
            if okI and type(a) == "table" then
                local row = { id = id, cat = cat, catName = type(ci) == "table" and ci.name or nil }
                for k, v in pairs(a) do if type(v) ~= "table" and type(v) ~= "function" then row[k] = v end end
                out[#out + 1] = row; n = n + 1
            end
        end
    end
    ns.db.lfgDump = out
    print(("|cfff2b3c2[르엘 BiS]|r 파티 찾기 목록 %d개를 저장했어요. /reload 하면 파일에 남아요."):format(n))
end


----------------------------------------------------------------------
-- 캐릭터 창 (CharItem.lua) 이 불러요: 칸마다 BiS 목표 · 다음 업그레이드 · 점수
--   새 지역 변수를 만들지 않으려고 ns 함수 하나로만 (BiS.lua 는 지역 변수 200개 한도)
----------------------------------------------------------------------
function ns.BiSCharInfo()
    B = B or ns.BiSData
    if not B or AS then return nil end
    local now = GetTime()
    if ns._bn.ci and now - ns._bn.ci.t < 2 then return ns._bn.ci.v end
    wipe(eqCache)
    local ok, rows = pcall(BuildRows, DB())
    if not ok or type(rows) ~= "table" then return nil end
    local fac = select(3, Me())
    local lv = select(4, Me())
    local out = { slots = {}, ups = {}, score = 0, best = 0 }
    for _, row in ipairs(rows) do
        local inv = row.inv
        local e = EqScore(inv) or 0
        out.score = out.score + e
        local info = { inv = inv, name = row.r and row.r.name, on = row.status == "on", target = row.target }
        if row.target and It(row.target) then
            local src = MainSource(It(row.target), fac)
            info.src = SourceLine(src)
            if src and src[1] == "d" then info.key = src[4]; info.stop = src[5] end
            local ts = Score(row.target, row.sfx)
            out.best = out.best + math.max(ts, info.on and e or 0)
        else
            out.best = out.best + e
        end
        out.slots[inv] = info
        -- 다음 업그레이드: 목표 + 대신 낄 것 중 지금 쓸 수 있고 제일 좋아지는 것 하나
        -- 점수 차(점)로 골라요 · % 는 그 칸 기준이라 낡은 템이면 수백 % 가 나와서 헷갈려요
        local bestG, bestId, bestP
        local cands = { row.target }
        for _, a in ipairs(row.alts or {}) do cands[#cands + 1] = a end
        for _, id in ipairs(cands) do
            if id and It(id) and EqID(inv) ~= id and not Blocked(id, Me(), lv) then
                local g, sc = Gain(id, inv, id == row.target and row.sfx or nil)
                local pts = (sc or 0) - (EqID(inv) and e or 0)
                if pts > 0.5 and (not bestP or pts > bestP) then bestG, bestId, bestP = g, id, pts end
            end
        end
        if bestId then
            local src = MainSource(It(bestId), fac)
            out.ups[#out.ups + 1] = { inv = inv, slot = row.r and row.r.name, id = bestId, gain = bestG or 0, src = SourceLine(src),
                key = src and src[1] == "d" and src[4] or nil, stop = src and src[1] == "d" and src[5] or nil, bis = bestId == row.target, empty = not EqID(inv), pts = bestP }
        end
    end
    table.sort(out.ups, function(a, b) return a.pts > b.pts end)
    ns._bn.ci = { t = now, v = out }
    return out
end

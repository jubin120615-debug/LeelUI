-- LeelUI / Gear.lua  (시험 중)
-- 장비 비교 A+B: 툴팁에 "르엘 점수"(내 역할 기준 점수 하나) + 토끼 한마디
--   * 못 끼는 장비(툴팁의 빨간 줄: 사슬 · 판금 · 레벨 · 직업)는 무조건 "못 껴요"
--   * 점수 = 능력치 × 역할별 무게 (탱커 · 근접 · 원거리 · 주문 · 힐러)
--   * 차이가 작으면 "비슷해요", 특수 효과가 있으면 "효과는 직접 봐 줘"
-- 지우고 싶으면: 허브에서 끄기, 또는 이 파일과 toc의 Gear.lua 줄을 지우면 끝

local _, ns = ...

-- 비교 기준 역할은 캐릭터마다 따로 (d.roles["이름-서버"]) · 예전엔 계정 전체가 하나라 부캐에도 그대로 적용됐어요
local function CharKey()
    local n = UnitName and UnitName("player")
    if not n or n == "" or n == UNKNOWNOBJECT then return nil end
    return n .. "-" .. ((GetRealmName and GetRealmName()) or "")
end
local function DB()
    ns.db.gear = ns.db.gear or {}
    local d = ns.db.gear
    if d.on == nil then d.on = true end
    if not getmetatable(d) and CharKey() then
        d.roles = d.roles or {}
        -- 옛 계정 공용 값: 지금 접속한 캐릭터에만 옮기고 지워요 (다른 캐릭은 자동)
        local old = rawget(d, "role")
        if old ~= nil then
            rawset(d, "role", nil)
            if d.roles[CharKey()] == nil then d.roles[CharKey()] = old end
        end
        setmetatable(d, {
            __index = function(t, k) if k == "role" then local key = CharKey(); return key and rawget(t, "roles")[key] or nil end end,
            __newindex = function(t, k, v)
                if k == "role" then local key = CharKey(); if key then rawget(t, "roles")[key] = v end
                else rawset(t, k, v) end
            end,
        })
    end
    return d                       -- d.role = nil(자동) | "tank" | "melee" | "ranged" | "caster" | "healer"  (이 캐릭터 것)
end
ns.GearDB = DB

local ROLE_NAME = { tank = "탱커", melee = "근접 딜", ranged = "원거리 딜", caster = "주문 딜", healer = "힐러" }
ns.GearRoleName = ROLE_NAME

----------------------------------------------------------------------
-- 역할: 특성 포인트가 제일 많은 계열로 짐작
----------------------------------------------------------------------
local TREE_ROLE = {
    WARRIOR = { "melee", "melee", "tank" },
    PALADIN = { "healer", "tank", "melee" },
    HUNTER  = { "ranged", "ranged", "ranged" },
    ROGUE   = { "melee", "melee", "melee" },
    PRIEST  = { "healer", "healer", "caster" },
    SHAMAN  = { "caster", "melee", "healer" },
    MAGE    = { "caster", "caster", "caster" },
    WARLOCK = { "caster", "caster", "caster" },
    DRUID   = { "caster", "melee", "healer" },
}
local function ClassTag() local _, c = UnitClass("player"); return c end

-- 전문화 (새 게임 판): 역할(TANK · HEALER · DAMAGER) + 주 능력치(지능 = 주문)로
local function SpecRole(cls)
    local getSpec = (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or GetSpecialization
    local getInfo = (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo) or GetSpecializationInfo
    if not (getSpec and getInfo) then return nil end
    local okS, spec = pcall(getSpec)
    if not okS or type(spec) ~= "number" or spec < 1 then return nil end
    local okI, _, name, _, _, role, primary = pcall(getInfo, spec)
    if not okI then return nil end
    if role == "TANK" then return "tank", name, spec end
    if role == "HEALER" then return "healer", name, spec end
    if role == "DAMAGER" then
        if cls == "HUNTER" then return "ranged", name, spec end
        if primary == 4 or primary == (LE_UNIT_STAT_INTELLECT or 4) then return "caster", name, spec end
        if primary == 1 or primary == 2 then return "melee", name, spec end
        -- 주 능력치를 안 알려 주면 직업으로
        local casters = { MAGE = true, WARLOCK = true, PRIEST = true }
        if casters[cls] then return "caster", name, spec end
        if cls == "DRUID" or cls == "SHAMAN" then
            -- 조화 · 정기는 1번 전문화
            return (spec == 1) and "caster" or "melee", name, spec
        end
        return "melee", name, spec
    end
    return nil
end
ns.GearSpecRole = SpecRole

-- 와우 포에버: 옛날식 특성 나무 3개가 새 게임 판 특성(C_Traits) 한 판에 나란히 들어 있어요
--   칸의 가로 자리(posX)로 왼쪽 · 가운데 · 오른쪽 나무를 나눠서 찍은 점수를 세요
--   (빈 가로 틈이 가장 큰 두 곳에서 자름 · 왼쪽부터 = 옛날 특성 창 탭 순서)
local function TraitTreePoints()
    local CT, TR = C_ClassTalents, C_Traits
    if not (CT and TR and CT.GetActiveConfigID and TR.GetConfigInfo and TR.GetTreeNodes and TR.GetNodeInfo) then return end
    local okC, cfg = pcall(CT.GetActiveConfigID)
    if not okC or not cfg then return end
    local okI, ci = pcall(TR.GetConfigInfo, cfg)
    local tree = okI and ci and ci.treeIDs and ci.treeIDs[1]
    if not tree then return end
    local okN, nodes = pcall(TR.GetTreeNodes, tree)
    if not okN or type(nodes) ~= "table" then return end
    local list, xs, seen = {}, {}, {}
    for _, nid in ipairs(nodes) do
        local ok, n = pcall(TR.GetNodeInfo, cfg, nid)
        if ok and n and n.posX and (n.isVisible ~= false) then
            local r = n.activeRank or n.currentRank or 0
            list[#list + 1] = { x = n.posX, r = r }
            if not seen[n.posX] then seen[n.posX] = true; xs[#xs + 1] = n.posX end
        end
    end
    if #xs < 3 then return end
    table.sort(xs)
    local gaps = {}
    for i = 2, #xs do gaps[#gaps + 1] = { g = xs[i] - xs[i - 1], at = (xs[i] + xs[i - 1]) / 2 } end
    table.sort(gaps, function(a, b) return a.g > b.g end)
    local c1, c2
    local g3 = gaps[3] and gaps[3].g or 0
    if gaps[2] and gaps[2].g > g3 * 1.3 then
        c1, c2 = gaps[1].at, gaps[2].at
        if c1 > c2 then c1, c2 = c2, c1 end
    else
        -- 틈이 뚜렷하지 않으면 전체 폭을 셋으로
        local lo, hi = xs[1], xs[#xs]
        c1, c2 = lo + (hi - lo) / 3, lo + (hi - lo) * 2 / 3
    end
    local pts = { 0, 0, 0 }
    for _, n in ipairs(list) do
        local t = (n.x < c1) and 1 or ((n.x < c2) and 2 or 3)
        pts[t] = pts[t] + n.r
    end
    return pts
end
ns.GearTraitPoints = TraitTreePoints

-- 자동 역할: 내가 실제로 찍은 특성이 먼저예요
--   (와우 포에버는 특성 나무를 쓰는데, 전문화 정보는 찍은 특성과 상관없이 같은 값을 줄 때가 있어서
--    전문화만 믿으면 캐릭마다 똑같은 역할이 나와요)
--   전문화 번호가 가장 많이 찍은 나무와 같을 때만 전문화의 자세한 역할(곰 탱커 등)을 써요
local function GuessRole()
    local cls = ClassTag()
    local sr, _, sspec = SpecRole(cls)
    -- 전문화가 하나뿐이면(와우 포에버: 이름 = 직업 이름) 특성과 상관없는 값이라 안 믿어요
    local okNS, nspec = pcall(GetNumSpecializations or function() return 2 end)
    if okNS and type(nspec) == "number" and nspec <= 1 then sr = nil end
    local map = TREE_ROLE[cls] or { "melee", "melee", "melee" }
    local best, bp = 1, -1
    if GetNumTalentTabs then
        for i = 1, (GetNumTalentTabs() or 0) do
            local pts = 0
            -- 1) 특성 하나하나의 찍은 점수를 더해요 (어느 판이든 GetTalentInfo 의 5번째 = 현재 점수)
            if GetNumTalents and GetTalentInfo then
                for j = 1, (GetNumTalents(i) or 0) do
                    local okT, _, _, _, _, rank = pcall(GetTalentInfo, i, j)
                    if okT and type(rank) == "number" then pts = pts + rank end
                end
            end
            -- 2) 안 되면 계열 정보에서: 클래식 = (이름, 아이콘, 점수) · 새 판 = (번호, 이름, 설명, 아이콘, 점수)
            if pts == 0 and GetTalentTabInfo then
                local r = { pcall(GetTalentTabInfo, i) }
                if r[1] then
                    if type(r[2]) == "string" and type(r[4]) == "number" then pts = r[4]
                    elseif type(r[3]) == "string" and type(r[6]) == "number" then pts = r[6] end
                end
            end
            if pts > bp then best, bp = i, pts end
        end
    end
    -- 옛날 특성 함수가 없거나 비었으면 새 판 특성(C_Traits)에서
    if bp <= 0 then
        local tp = TraitTreePoints()
        if tp then for i = 1, 3 do if tp[i] > bp then best, bp = i, tp[i] end end end
    end
    if bp > 0 then
        if sr and sspec == best then return sr end
        return map[best] or "melee"
    end
    if sr then return sr end
    if bp <= 0 then
        -- 특성이 없으면 직업 기본
        local def = { WARRIOR = "melee", PALADIN = "melee", HUNTER = "ranged", ROGUE = "melee", PRIEST = "healer",
                      SHAMAN = "melee", MAGE = "caster", WARLOCK = "caster", DRUID = "melee" }
        return def[cls] or "melee"
    end
    return map[best] or "melee"
end

-- 특성 짐작은 5초에 한 번만 (BiS 창이 점수를 수천 번 셀 때마다 특성을 다 훑지 않게)
local guessT, guessV = -100, nil
function ns.GearRoleForget() guessV = nil end
local function Role()
    if DB().role then return DB().role end
    local now = GetTime and GetTime() or 0
    if not guessV or now - guessT > 5 then guessV, guessT = GuessRole(), now end
    return guessV
end
ns.GearRole = Role

----------------------------------------------------------------------
-- 무게 (대략): 이 숫자만 고치면 판정이 바뀌어요
----------------------------------------------------------------------
-- 와우 포에버 기준 무게 (2026-12-05 갱신)
--   * WoWSims forever 의 60레벨 시뮬 무게(EP, MIT 라이선스 · LICENSE-WoWSims.txt)를 그 역할의 주 능력치 1 = 1.0 으로 나눈 값
--     (wowsims/forever acf2abe · 2026-12-05) · 시뮬이 없는 특성(법사 · 흑마 · 신성 · 보호 성기사 · 복원 주술 · 회복 드루)은 예전 값
--   * 적중은 "8% (주문 17%) 아래일 때" 값이에요 · 넘으면 HitFactor 가 줄여요 (쌍수 흰 공격은 27%까지 절반)
--   * 12월 1일 핫픽스: 체력 1 = 생명력 15 (전엔 10) → 딜러 · 힐러 체력 무게를 올렸어요
--   * 아이템 능력치는 등급으로 붙어요: 적중도 10 = 1%, 치명타 등급 14 = 1%
--   * 2026-12-17 (wowsims/forever 12-16 자료): 주문 관통(PIERCE) · 방어구 관통(ARP) · 5초당 생명력(HP5) 무게를 더했어요
--     시뮬 값이 있는 특성만 (암흑 사제 · 정기/고양 주술사 · 징벌 성기사 · 도적 · 전사 · 사냥꾼 · 방어 전사) · 나머지는 0
--   * 2026-12-24 (wowsims/forever 12-24 자료): 징벌 성기사 무게를 새 시뮬 값(봉인 해제 · P1 세트)으로
--   * 2027-01-01 (wowsims/forever e9a5db42): 사냥꾼 가속 (원거리 0.71 → 0.84 · 근접 0.83 → 1.14)
-- 단위: 그 직업 · 역할의 제일 중요한 능력치 1점 = 1.0
local W = {}
local function Def(cls, role, t) W[cls] = W[cls] or {}; W[cls][role] = t end

-- 근접 (힘 직업) · 시뮬: 분노 전사 · 징벌 성기사(봉인 해제) · 고양 주술사
local STR_MELEE = { STR = 1.0, AGI = 0.77, AP = 0.45, CRIT = 1.03, HIT = 2.29, EXP = 1.07, HASTE = 0.8, ARP = 0.18, DPS = 5.7, STA = 0.2, ARMOR = 0.004 }
Def("WARRIOR", "melee", STR_MELEE)
Def("PALADIN", "melee", { STR = 1.0, AGI = 0.75, AP = 0.42, CRIT = 1.02, HIT = 2.8, EXP = 2.23, HASTE = 0.86, INT = 0.46, SP = 0.61, PIERCE = 0.07, ARP = 0.1, DPS = 5.9, STA = 0.2, ARMOR = 0.004 })
Def("SHAMAN",  "melee", { STR = 1.0, AGI = 0.7, AP = 0.45, INT = 1.0, SPI = 0.13, SP = 0.63, CRIT = 1.32, HIT = 3.5, EXP = 2.28, HASTE = 1.15, PIERCE = 1.4, ARP = 0.18, DPS = 6.6, STA = 0.2, ARMOR = 0.004 })
-- 근접 (민첩 직업) · 시뮬: 전투 도적(사악한 일격) · 야성 고양이 · 생존 근접 사냥꾼
Def("ROGUE",   "melee", { AGI = 1.0, STR = 0.56, AP = 0.51, CRIT = 0.87, HIT = 1.23, EXP = 1.3, HASTE = 0.88, PIERCE = 0.1, ARP = 0.21, DPS = 5.4, STA = 0.2, ARMOR = 0.004 })
Def("DRUID",   "melee", { AGI = 1.0, STR = 0.88, AP = 0.36, INT = 0.08, CRIT = 0.78, HIT = 0.85, EXP = 0.81, HASTE = 0.31, MP5 = 0.1, DPS = 3.2, STA = 0.2, ARMOR = 0.006 })
Def("HUNTER",  "melee", { AGI = 1.0, STR = 0.38, AP = 0.34, RAP = 0.14, INT = 0.69, CRIT = 1.13, HIT = 2.32, EXP = 1.84, HASTE = 1.14, ARP = 0.15, MP5 = 0.22, DPS = 4.5, RDPS = 0.23, STA = 0.2, ARMOR = 0.004 })
-- 원거리 (사냥꾼) · 시뮬: 기본 사격 (붙박이 사격 프리셋은 마나를 아주 많이 써서 지능 · 마나 회복이 너무 컸어요)
Def("HUNTER",  "ranged", { AGI = 1.0, RAP = 0.34, AP = 0.1, INT = 0.44, SPI = 0.03, CRIT = 0.87, HIT = 1.32, HASTE = 0.84, ARP = 0.12, MP5 = 0.1, RDPS = 3.3, DPS = 0.5, STA = 0.2, ARMOR = 0.004 })
-- 탱커 · 시뮬: 방어 전사(균형) · 수호 곰 · 적중은 시뮬 장비가 이미 상한이라 예전 값
local TANK = { STA = 1.0, HP5 = 0.06, ARMOR = 0.061, DEF = 0.5, DODGE = 0.15, PARRY = 0.15, BLOCK = 0.1, BLOCKVAL = 0.7, STR = 0.55, AGI = 0.5, AP = 0.23, CRIT = 0.37, HASTE = 0.23, HIT = 0.6, EXP = 1.79, DPS = 1.2 }
Def("WARRIOR", "tank", TANK)
Def("PALADIN", "tank", { STA = 1.0, ARMOR = 0.06, DEF = 0.6, DODGE = 0.2, PARRY = 0.2, BLOCK = 0.2, BLOCKVAL = 0.6, STR = 0.45, AGI = 0.4, SP = 0.45, CRIT = 0.3, HIT = 0.6, EXP = 1.5, DPS = 1.2 })
Def("DRUID",   "tank", { STA = 1.0, ARMOR = 0.198, AGI = 0.34, STR = 0.41, AP = 0.19, DEF = 0.44, DODGE = 0.3, CRIT = 0.32, HASTE = 0.28, HIT = 0.75, EXP = 1.46, DPS = 2.6 })
-- 주문 딜 · 시뮬: 암흑 사제 · 정기 주술사 · 조화 드루이드 (법사 · 흑마는 시뮬 무게가 없어 예전 값)
local CASTER = { SP = 1.0, HEAL = 0.33, HIT = 1.1, CRIT = 0.7, HASTE = 0.7, INT = 0.35, SPI = 0.1, MP5 = 0.4, STA = 0.18, ARMOR = 0.002 }
Def("MAGE", "caster", CASTER)
Def("WARLOCK", "caster", { SP = 1.0, HEAL = 0.33, HIT = 1.1, CRIT = 0.6, HASTE = 0.7, INT = 0.3, SPI = 0.3, MP5 = 0.3, STA = 0.4, ARMOR = 0.002 })
Def("PRIEST", "caster", { SP = 1.0, HEAL = 0.33, PIERCE = 2.49, HIT = 1.2, CRIT = 0.99, HASTE = 0.05, INT = 0.26, SPI = 0.1, MP5 = 0.05, STA = 0.18, ARMOR = 0.002 })
Def("SHAMAN", "caster", { SP = 1.0, HEAL = 0.33, PIERCE = 1.81, HIT = 1.18, CRIT = 0.61, HASTE = 1.23, INT = 0.19, SPI = 0.02, MP5 = 0.05, STA = 0.18, ARMOR = 0.002 })
Def("DRUID",  "caster", { SP = 1.0, HEAL = 0.33, HIT = 1.15, CRIT = 0.72, HASTE = 1.0, INT = 0.23, SPI = 0.02, MP5 = 0.08, STA = 0.18, ARMOR = 0.002 })
Def("PALADIN","caster", { SP = 1.0, HEAL = 0.33, HIT = 1.0, CRIT = 0.7, HASTE = 0.6, INT = 0.4, SPI = 0.1, MP5 = 0.5, STR = 0.2, STA = 0.2, ARMOR = 0.002 })
-- 힐러 · 시뮬: 신성 사제 (단일 대상) · 나머지 힐러는 시뮬이 없어 예전 값
Def("PRIEST",  "healer", { SP = 1.0, HEAL = 1.0, INT = 0.35, MP5 = 0.6, SPI = 0.3, CRIT = 0.3, HASTE = 0.5, STA = 0.18, ARMOR = 0.002 })
Def("DRUID",   "healer", { SP = 1.0, HEAL = 1.0, SPI = 0.6, INT = 0.5, MP5 = 1.0, CRIT = 0.55, HASTE = 0.5, STA = 0.18, ARMOR = 0.002 })
Def("SHAMAN",  "healer", { SP = 1.0, HEAL = 1.0, INT = 0.55, SPI = 0.5, MP5 = 1.0, CRIT = 0.6, HASTE = 0.5, STA = 0.18, ARMOR = 0.002 })
Def("PALADIN", "healer", { SP = 1.0, HEAL = 1.0, INT = 0.65, CRIT = 0.75, MP5 = 1.0, SPI = 0.3, HASTE = 0.5, STA = 0.18, ARMOR = 0.002 })

-- 그 직업에 없는 역할을 고르면 가까운 것으로
local ROLE_FALLBACK = {
    tank = function(cls) return W.WARRIOR.tank end,
    melee = function(cls) return STR_MELEE end,
    ranged = function(cls) return W.HUNTER.ranged end,
    caster = function(cls) return CASTER end,
    healer = function(cls) return W.PRIEST.healer end,
}

-- 적중이 이미 상한이면 적중 무게를 줄여요 (2026-11 확인: 근접 · 원거리 8% · 주문 17% · 쌍수 흰 공격 27%)
--   와우 포에버는 근접 · 원거리 · 주문 적중이 하나로 합쳐져요
local function HitPct(role)
    local ok, pct = pcall(function()
        if role == "caster" or role == "healer" then
            local r = (GetCombatRatingBonus and CR_HIT_SPELL) and GetCombatRatingBonus(CR_HIT_SPELL) or 0
            return r + ((GetSpellHitModifier and GetSpellHitModifier()) or 0)
        end
        local cr = (role == "ranged") and CR_HIT_RANGED or CR_HIT_MELEE
        local r = (GetCombatRatingBonus and cr) and GetCombatRatingBonus(cr) or 0
        return r + ((GetHitModifier and GetHitModifier()) or 0)
    end)
    if not ok or type(pct) ~= "number" or (issecretvalue and issecretvalue(pct)) then return nil end
    return pct
end
ns.GearHitPct = HitPct   -- 캐릭터 창 「내 장비 점검」 적중 막대
-- 보조 손에 무기를 들었나 (쌍수면 8%를 넘어도 흰 공격 빗나감이 27%까지 줄어요)
local function DualWielding()
    local l = GetInventoryItemLink and GetInventoryItemLink("player", 17)
    if not l then return false end
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local ok, _, _, _, loc = pcall(instant, l)
    return ok and (loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONOFFHAND") or false
end
-- 적중 무게 배수: 1 = 그대로 · 0.5 = 쌍수 흰 공격만 남음 · 0.1 = 상한
local function HitFactor(role)
    local pct = HitPct(role)
    if not pct then return 1 end
    if role == "caster" or role == "healer" then return pct >= 17 and 0.1 or 1 end
    if pct < 8 then return 1 end
    if role ~= "tank" and DualWielding() then return pct >= 27 and 0.1 or 0.5 end
    return 0.1
end

local wCache, wKey
local function Weights()
    -- 르엘 BiS 에서 다른 직업을 볼 때: ns.GearAs = { cls = "WARRIOR", role = "tank" } (적중 상한은 안 따져요)
    local as = ns.GearAs
    local r, cls = (as and as.role) or Role(), (as and as.cls) or ClassTag()
    local hf = as and 1 or HitFactor(r)
    -- 레벨업 중(60 아래): 시뮬은 60레벨 공대 기준이라 혼자 사냥할 땐 체력이 더 중요하고,
    --   사냥꾼은 마나(지능 · 정신력 · 마나 회복)가 덜 중요해요 (펫 · 자동 사격으로 마나를 적게 써요)
    local lv = (not as) and UnitLevel and UnitLevel("player") or 60
    local lvUp = type(lv) == "number" and lv < 60
    local key = (cls or "") .. r .. hf .. (lvUp and "L" or "")
    if wCache and wKey == key then return wCache end
    local base = (W[cls] and W[cls][r]) or ROLE_FALLBACK[r](cls)
    local w = {}
    for k, v in pairs(base) do w[k] = v end
    w.HIT = (w.HIT or 0) * hf
    if lvUp then
        if r ~= "tank" then w.STA = math.max(w.STA or 0, 0.35) end
        if cls == "HUNTER" then
            for _, k in ipairs({ "INT", "SPI", "MP5" }) do if w[k] then w[k] = w[k] * 0.5 end end
        end
    end
    -- 주문 공격력(피해만): 힐러에겐 거의 쓸모없고, 나머지는 주문력과 같아요
    if w.SPD == nil then w.SPD = (r == "healer") and 0.1 or (w.SP or 0) end
    wCache, wKey = w, key
    return w
end
ns.GearWeights = Weights

local STAT_NAME = {
    STR = "힘", AGI = "민첩", STA = "체력", INT = "지능", SPI = "정신력", ARMOR = "방어도",
    AP = "전투력", RAP = "원거리 전투력", SP = "주문력", SPD = "주문 공격력", HEAL = "치유량", MP5 = "마나 회복",
    CRIT = "치명타", HIT = "적중", DEF = "방어 숙련", DODGE = "회피", PARRY = "무기 막기", BLOCK = "방패 막기",
    DPS = "무기 공격력", RDPS = "원거리 무기 공격력",
    EXP = "숙련", HASTE = "가속", BLOCKVAL = "방패 막기 수치",
    PIERCE = "주문 관통", ARP = "방어구 관통", HP5 = "생명력 회복",
}
local STAT_EN = {
    STR = "Strength", AGI = "Agility", STA = "Stamina", INT = "Intellect", SPI = "Spirit", ARMOR = "Armor",
    AP = "Attack Power", RAP = "Ranged AP", SP = "Spell Power", SPD = "Spell Damage", HEAL = "Healing", MP5 = "MP5",
    CRIT = "Crit", HIT = "Hit", DEF = "Defense", DODGE = "Dodge", PARRY = "Parry", BLOCK = "Block",
    DPS = "Weapon DPS", RDPS = "Ranged DPS", EXP = "Expertise", HASTE = "Haste", BLOCKVAL = "Block Value",
    PIERCE = "Spell Piercing", ARP = "Armor Pen", HP5 = "HP5",
}
ns.GearStatNameEn = STAT_EN
-- 토끼가 쓰는 쉬운 말
local STAT_EASY = {
    STR = "힘", AGI = "민첩", STA = "체력", INT = "마나", SPI = "마나 회복", ARMOR = "방어도",
    AP = "공격력", RAP = "원거리 공격력", SP = "주문 위력", SPD = "주문 공격력", HEAL = "치유량", MP5 = "마나 회복",
    CRIT = "치명타", HIT = "적중", DEF = "방어", DODGE = "회피", PARRY = "막기", BLOCK = "방패 막기",
    DPS = "무기 공격력", RDPS = "원거리 무기 공격력",
    EXP = "숙련", HASTE = "가속", BLOCKVAL = "방패 막기",
    PIERCE = "주문 관통", ARP = "방어구 관통", HP5 = "생명력 회복",
}

----------------------------------------------------------------------
-- 능력치 읽기: GetItemStats + 착용 효과 글줄
----------------------------------------------------------------------
local KEYMAP = {
    ITEM_MOD_STRENGTH_SHORT = "STR", ITEM_MOD_AGILITY_SHORT = "AGI", ITEM_MOD_STAMINA_SHORT = "STA",
    ITEM_MOD_INTELLECT_SHORT = "INT", ITEM_MOD_SPIRIT_SHORT = "SPI", RESISTANCE0_NAME = "ARMOR",
    ITEM_MOD_ATTACK_POWER_SHORT = "AP", ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "RAP",
    ITEM_MOD_SPELL_POWER_SHORT = "SP", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "SPD",   -- SPD = 주문 공격력(피해만 · 치유엔 안 들어가요)
    ITEM_MOD_SPELL_HEALING_DONE_SHORT = "HEAL", ITEM_MOD_MANA_REGENERATION_SHORT = "MP5",
    ITEM_MOD_POWER_REGEN0_SHORT = "MP5",
    ITEM_MOD_CRIT_RATING_SHORT = "CRIT", ITEM_MOD_HIT_RATING_SHORT = "HIT",
    ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEF", ITEM_MOD_DODGE_RATING_SHORT = "DODGE",
    ITEM_MOD_PARRY_RATING_SHORT = "PARRY", ITEM_MOD_BLOCK_RATING_SHORT = "BLOCK",
    ITEM_MOD_BLOCK_VALUE_SHORT = "BLOCKVAL", ITEM_MOD_EXPERTISE_RATING_SHORT = "EXP",
    ITEM_MOD_HASTE_RATING_SHORT = "HASTE", ITEM_MOD_HASTE_MELEE_RATING_SHORT = "HASTE", ITEM_MOD_HASTE_SPELL_RATING_SHORT = "HASTE",
    ITEM_MOD_HASTE_RANGED_RATING_SHORT = "HASTE",
    ITEM_MOD_HIT_MELEE_RATING_SHORT = "HIT", ITEM_MOD_HIT_RANGED_RATING_SHORT = "HIT", ITEM_MOD_HIT_SPELL_RATING_SHORT = "HIT",
    ITEM_MOD_CRIT_MELEE_RATING_SHORT = "CRIT", ITEM_MOD_CRIT_RANGED_RATING_SHORT = "CRIT", ITEM_MOD_CRIT_SPELL_RATING_SHORT = "CRIT",
    ITEM_MOD_MANA_SHORT = nil,
    ITEM_MOD_SPELL_PENETRATION_SHORT = "PIERCE", ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT = "ARP",
    ITEM_MOD_HEALTH_REGEN_SHORT = "HP5", ITEM_MOD_HEALTH_REGENERATION_SHORT = "HP5",
}

local function Num(s) local t = (s or ""):gsub(",", ""); return tonumber(t) end

-- 착용 효과 한 줄에서 아는 능력치를 꺼냄. 모르는 효과면 nil
local function ParseEquipLine(t)
    local n
    -- 와우 포에버: "치유량이 최대 90만큼, 주문 공격력이 최대 30만큼" (치유 장비에 주문 공격력이 같이)
    local h1 = t:match("치유량이 최대 ([%d,]+)")
    local d1 = t:match("주문 공격력이 최대 ([%d,]+)") or t:match("주문 공격력이 ([%d,]+)")
    if h1 and d1 then return "HEAL", Num(h1), "SPD", Num(d1) end
    local h2, d2 = t:match("healing done by up to ([%d,]+) and damage done by up to ([%d,]+)")
    if h2 and d2 then return "HEAL", Num(h2), "SPD", Num(d2) end
    if d1 then return "SPD", Num(d1) end
    -- 등급 글줄 (와우 포에버): "치명타 적중도가 14만큼", "적중도가 10만큼", "가속도가", "숙련도가"
    -- 영어 게임 글줄
    n = t:match("critical strike rating by ([%d,]+)")
    if n then return "CRIT", Num(n) end
    n = t:match("haste rating by ([%d,]+)")
    if n then return "HASTE", Num(n) end
    n = t:match("expertise rating by ([%d,]+)")
    if n then return "EXP", Num(n) end
    n = t:match("hit rating by ([%d,]+)")
    if n then return "HIT", Num(n) end
    n = t:match("defense rating by ([%d,]+)")
    if n then return "DEF", Num(n) end
    n = t:match("damage and healing done by magical spells and effects by up to ([%d,]+)") or t:match("spell power by ([%d,]+)")
    if n then return "SP", Num(n) end
    n = t:match("healing done by up to ([%d,]+)") or t:match("healing done by spells and effects by up to ([%d,]+)")
    if n then return "HEAL", Num(n) end
    n = t:match("([%d,]+) mana per 5 sec")
    if n then return "MP5", Num(n) end
    n = t:match("ranged attack power by ([%d,]+)")
    if n then return "RAP", Num(n) end
    n = t:match("attack power by ([%d,]+)")
    if n then return "AP", Num(n) end
    n = t:match("chance to get a critical strike by ([%d%.]+)%%") or t:match("critical strike with spells by ([%d%.]+)%%")
    if n then return "CRIT", Num(n) * 14 end
    n = t:match("chance to hit by ([%d%.]+)%%") or t:match("hit with spells by ([%d%.]+)%%")
    if n then return "HIT", Num(n) * 10 end
    n = t:match("chance to dodge an attack by ([%d%.]+)%%")
    if n then return "DODGE", Num(n) * 12 end
    n = t:match("chance to parry an attack by ([%d%.]+)%%")
    if n then return "PARRY", Num(n) * 12 end
    n = t:match("치명타 적중도가 ([%d,]+)") or t:match("치명타 등급이 ([%d,]+)")
    if n then return "CRIT", Num(n) end
    n = t:match("가속도가 ([%d,]+)") or t:match("가속 등급이 ([%d,]+)")
    if n then return "HASTE", Num(n) end
    n = t:match("숙련도가 ([%d,]+)") and not t:find("방어 숙련") and t:match("숙련도가 ([%d,]+)")
    if n then return "EXP", Num(n) end
    n = t:match("적중도가 ([%d,]+)") or t:match("적중 등급이 ([%d,]+)")
    if n then return "HIT", Num(n) end
    n = t:match("피해와 치유량이 최대 ([%d,]+)") or t:match("피해 및 치유량이 최대 ([%d,]+)") or t:match("주문력이 ([%d,]+)")
    if n then return "SP", Num(n) end
    n = t:match("치유량이 최대 ([%d,]+)") or t:match("치유량이 ([%d,]+)")
    if n then return "HEAL", Num(n) end
    n = t:match("5초마다 ([%d,]+)의 마나") or t:match("5초당 ([%d,]+)의 마나") or t:match("매 5초마다 마나가 ([%d,]+)")
    if n then return "MP5", Num(n) end
    n = t:match("원거리 전투력이 ([%d,]+)")
    if n then return "RAP", Num(n) end
    n = t:match("전투력이 ([%d,]+)")
    if n then return "AP", Num(n) end
    n = t:match("치명타.-([%d%.]+)%%")
    if n then return "CRIT", Num(n) * 14 end
    n = t:match("적중.-([%d%.]+)%%")
    if n then return "HIT", Num(n) * 10 end
    n = t:match("방어 숙련도가 ([%d,]+)") or t:match("방어 숙련도 %+([%d,]+)")
    if n then return "DEF", Num(n) end
    n = t:match("회피.-([%d%.]+)%%")
    if n then return "DODGE", Num(n) * 12 end
    n = t:match("무기 막기.-([%d%.]+)%%")
    if n then return "PARRY", Num(n) * 12 end
end

local function IsRed(c)
    if not c then return false end
    local r, g, b
    if type(c) == "table" then
        if c.GetRGB then r, g, b = c:GetRGB() else r, g, b = c.r, c.g, c.b end
    end
    return type(r) == "number" and r > 0.9 and (g or 1) < 0.3 and (b or 1) < 0.3
end

-- 툴팁 자료 → { stats = {}, effect = bool, red = "사슬" or nil }
local function ReadLines(data, out)
    if type(data) ~= "table" or type(data.lines) ~= "table" then return end
    for i = 2, #data.lines do
        local ln = data.lines[i]
        local lt, rt = ln and ln.leftText, ln and ln.rightText
        if i <= 10 and not out.red then
            if type(rt) == "string" and rt ~= "" and IsRed(ln.rightColor) then out.red = rt
            elseif type(lt) == "string" and lt ~= "" and IsRed(ln.leftColor) then out.red = lt end
        end
        if type(lt) == "string" then
            local eq = lt:match("^착용 효과:%s*(.+)") or lt:match("^Equip:%s*(.+)")
            if eq then
                local k, v, k2, v2 = ParseEquipLine(eq)
                local api = out.api or {}
                if k and v then
                    -- 게임 능력치 목록(GetItemStats)에 이미 있으면 글줄로 또 더하지 않아요
                    if not api[k] then out.stats[k] = (out.stats[k] or 0) + v end
                    if k2 and v2 and not api[k2] then out.stats[k2] = (out.stats[k2] or 0) + v2 end
                else out.effect = true end
            elseif lt:match("^사용 효과:") or lt:match("^발동 효과:") or lt:match("^Use:") or lt:match("^Chance on hit:") then
                out.effect = true
            end
            -- 무기 초당 공격력: "(초당 공격력 12.3)"
            local dps = lt:match("초당 공격력 ([%d%.]+)") or lt:match("([%d%.]+) damage per second")
            if dps then out.dps = tonumber(dps) end
        end
    end
end

local cache = {}
local function ItemInfo(link, data)
    if not link then return end
    local c = cache[link]
    if c and (not data or c.fromData) then
        -- 빨간 줄(못 쓰는 이유)은 그때그때 새로: 무기 기술을 배우면 바로 풀려요
        if data then local t = { stats = {} }; ReadLines(data, t); c.red = t.red end
        return c
    end
    c = { stats = {}, effect = false }
    local getStats = (C_Item and C_Item.GetItemStats) or GetItemStats
    if getStats then
        local ok, t = pcall(getStats, link)
        if ok and type(t) == "table" then
            for k, v in pairs(t) do
                local key = KEYMAP[k]
                if key and type(v) == "number" then
                    c.stats[key] = (c.stats[key] or 0) + v
                    c.api = c.api or {}; c.api[key] = true
                end
                if k == "ITEM_MOD_DAMAGE_PER_SECOND_SHORT" and type(v) == "number" then c.dps = v end
            end
        end
    end
    if not data and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, d = pcall(C_TooltipInfo.GetHyperlink, link)
        if ok then data = d end
    end
    ReadLines(data, c)
    c.fromData = data ~= nil
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if instant then
        local ok, _, _, _, equipLoc, _, classID = pcall(instant, link)
        if ok then c.equipLoc = equipLoc; c.classID = classID end
    end
    cache[link] = c
    return c
end

-- 주문력(피해와 치유 둘 다) = 주문 공격력 + 치유량 으로 풀어서 셈해요
--   게임 비교 창처럼 "주문 공격력 +5 · 주문 치유 -24" 로 맞춰 보려고
--   (안 풀면 "피해와 치유량 20" ↔ "치유량 44 · 주문 공격력 15" 가 주문력 +20 · 주문 공격력 -15 · 치유량 -44 로 나왔어요)
local function Expand(stats)
    if not stats.SP then return stats end
    local o = {}
    for k, v in pairs(stats) do o[k] = v end
    o.SPD = (o.SPD or 0) + o.SP
    o.HEAL = (o.HEAL or 0) + o.SP
    o.SP = nil
    return o
end

local function Score(info, slotKind)
    local w = Weights()
    local s, parts = 0, {}
    local healer = ((ns.GearAs and ns.GearAs.role) or Role()) == "healer"
    local st = Expand(info.stats)
    for k, v in pairs(st) do
        local wk = w[k] or 0
        if k == "HEAL" and st.SPD and not healer then wk = 0 end
        parts[k] = v * wk
        s = s + v * wk
    end
    if info.dps then
        local key = (slotKind == "ranged") and "RDPS" or "DPS"
        local wk = w[key] or 0
        parts[key] = info.dps * wk
        s = s + info.dps * wk
    end
    return s, parts
end

----------------------------------------------------------------------
-- 어느 칸과 비교할지
----------------------------------------------------------------------
local LOC_SLOT = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
local SLOT_NAME = { [1] = "머리", [2] = "목", [3] = "어깨", [5] = "가슴", [6] = "허리", [7] = "다리", [8] = "발",
    [9] = "손목", [10] = "손", [11] = "반지", [12] = "반지", [13] = "장신구", [14] = "장신구", [15] = "망토",
    [16] = "무기", [17] = "보조 손", [18] = "원거리" }

ns.GearStatName, ns.GearSlotName = STAT_NAME, SLOT_NAME
function ns.GearForget(link) if link then cache[link] = nil end end
local DUAL = { WARRIOR = true, ROGUE = true, HUNTER = true }   -- 쌍수 가능 (주술사는 특성이 있어야 해서 빼요)

local function EquippedInfo(slot)
    local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
    if not link then return nil end
    local data
    if C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
        local ok, d = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
        if ok then data = d end
    end
    return ItemInfo(link, data), link
end

-- 결과: { kind = "cant"|"empty"|"up"|"down"|"same", new, cur, diff, slot, reason, gain, loss, unused, effect }
local function Judge(link, data)
    local info = ItemInfo(link, data)
    if not info or not info.equipLoc or info.equipLoc == "" then return end
    local slots = LOC_SLOT[info.equipLoc]
    if not slots then return end
    local res = { effect = info.effect }
    if info.red then
        res.kind = "cant"; res.reason = info.red
        return res
    end
    -- 무기 칸 정리: 지금 양손 무기를 들고 있거나, 쌍수를 못 드는 직업이면 보조 손과 비교하지 않아요
    local mhLink = GetInventoryItemLink and GetInventoryItemLink("player", 16)
    local mhInfo = mhLink and ItemInfo(mhLink)
    local twoHanded = mhInfo and mhInfo.equipLoc == "INVTYPE_2HWEAPON"
    if info.equipLoc == "INVTYPE_WEAPON" then
        if twoHanded or not DUAL[ClassTag()] then slots = { 16 } end
    elseif slots[1] == 17 and twoHanded then
        res.kind = "twohand"
        return res
    end
    local kind = (slots[1] == 18) and "ranged" or nil
    local newS, newParts = Score(info, kind)
    res.new = newS

    -- 비교할 칸: 두 칸짜리(반지 · 장신구 · 한손 무기)는 더 약한 쪽
    local curS, curInfo, curSlot
    for _, sl in ipairs(slots) do
        local ci, cl = EquippedInfo(sl)
        if cl == link then return end            -- 지금 끼고 있는 그 템
        local sc = ci and Score(ci, kind) or -1  -- 빈 칸은 -1
        if curS == nil or sc < curS then curS, curInfo, curSlot = sc, ci, sl end
    end
    res.slot = curSlot
    if curS == nil or curS < 0 then res.kind = "empty"; return res end

    -- 능력치를 그대로 더해서 비교 (두손 무기 ↔ 지금 한손 + 보조 손)
    local function Raw(ci, into)
        for k, v in pairs(Expand(ci.stats)) do into[k] = (into[k] or 0) + v end
        if ci.dps then local key = (kind == "ranged") and "RDPS" or "DPS"; into[key] = (into[key] or 0) + ci.dps end
    end
    local newRaw, curRaw = {}, {}
    Raw(info, newRaw); Raw(curInfo, curRaw)
    if info.equipLoc == "INVTYPE_2HWEAPON" then
        local oi = EquippedInfo(17)
        if oi then curS = curS + Score(oi); Raw(oi, curRaw) end
    end
    res.cur = curS
    res.diff = newS - curS

    -- 바뀌는 능력치를 셋으로: 늘어서 좋은 것 · 줄어서 아쉬운 것 · 이 역할은 안 쓰는 것
    local w = {}
    for k, v in pairs(Weights()) do w[k] = v end
    -- 치유량: 주문 공격력이 따로 붙어 있으면 딜러에겐 안 쳐요 (Score 와 같게)
    if Role() ~= "healer" and (newRaw.SPD or curRaw.SPD) then w.HEAL = 0 end
    local gains, losses, unused = {}, {}, {}
    local keys = {}
    for k in pairs(newRaw) do keys[k] = true end
    for k in pairs(curRaw) do keys[k] = true end
    for k in pairs(keys) do
        local d = (newRaw[k] or 0) - (curRaw[k] or 0)
        if math.abs(d) >= 0.05 then
            local wd = d * (w[k] or 0)
            local e = { k = k, d = d, wd = wd }
            if (w[k] or 0) == 0 then unused[#unused + 1] = e
            elseif wd > 0 then gains[#gains + 1] = e
            else losses[#losses + 1] = e end
        end
    end
    table.sort(gains, function(x, y) return x.wd > y.wd end)
    table.sort(losses, function(x, y) return x.wd < y.wd end)
    table.sort(unused, function(x, y) return math.abs(x.d) > math.abs(y.d) end)
    res.gains, res.losses, res.unusedList = gains, losses, unused
    res.newRaw, res.curRaw = newRaw, curRaw
    res.gain = gains[1] and gains[1].k
    res.loss = losses[1] and losses[1].k
    res.unused = unused[1] and unused[1].k
    local base = math.max(math.abs(curS), 4)
    -- 한쪽으로만 바뀌면(늘기만 / 줄기만) 차이가 작아도 결론을 내요
    --   (낮은 레벨 장비는 방어도만 다른 경우가 많아서 "비슷비슷해"로 나오던 문제)
    if #gains > 0 and #losses == 0 then res.kind = "up"
    elseif #losses > 0 and #gains == 0 then res.kind = "down"
    elseif math.abs(res.diff) < math.max(1.5, base * 0.05) then res.kind = "same"
    elseif res.diff > 0 then res.kind = "up" else res.kind = "down" end
    return res
end
ns.GearJudge = Judge
-- 르엘 BiS 가 같은 무게로 셈하려고: 능력치 표 { stats = {...}, dps = n } 점수 · 낀 템 점수
ns.GearScore = Score
-- 지금 낀 템의 능력치 (르엘 BiS 요약 줄: 바꾸면 무엇이 오르고 내리나)
function ns.GearSlotStats(slot)
    local ci = EquippedInfo(slot)
    -- "주문력"(SP) 은 주문 공격력 + 치유량 둘로 나눠서 (르엘 BiS 자료와 같은 이름으로)
    return ci and Expand(ci.stats) or nil
end
function ns.GearScoreSlot(slot)
    local ci = EquippedInfo(slot)
    if not ci then return nil end
    -- 새 능력치(주문 관통 · 방어구 관통 · 생명력 회복)는 게임 글줄에서 못 읽을 수 있어요 → 르엘 아이템 자료에 있으면 거기서 채워요
    --   (안 그러면 드랍 · BiS 후보만 이 능력치를 쳐서 「업그레이드」가 부풀어요)
    local id = GetInventoryItemID and GetInventoryItemID("player", slot)
    local bd = id and ns.BiSData and ns.BiSData.items and ns.BiSData.items[id]
    if bd and type(bd[9]) == "string" and ci.stats then
        for k, v in bd[9]:gmatch("(%u+%d?)=([%d%.%-]+)") do
            if (k == "PIERCE" or k == "ARP" or k == "HP5") and not ci.stats[k] then ci.stats[k] = tonumber(v) end
        end
    end
    return (Score(ci, slot == 18 and "ranged" or nil))
end

----------------------------------------------------------------------
-- 보여 주기: 툴팁 줄 + 토끼 말풍선
----------------------------------------------------------------------
local C = ns.C or {}
local bubble
local function MakeBubble()
    if bubble then return bubble end
    local f = CreateFrame("Frame", "LeelUI_GearBubble", UIParent)
    f:SetFrameStrata("TOOLTIP"); f:SetFrameLevel(50)
    f:SetSize(200, 30)
    if ns.RoundRect then
        f.bg = ns.RoundRect(f, 10, { 1, 0.953, 0.965 }, "BACKGROUND", 0, 0)
    else
        local t = f:CreateTexture(nil, "BACKGROUND"); t:SetAllPoints(); t:SetColorTexture(1, 0.953, 0.965, 1)
    end
    local bun = f:CreateTexture(nil, "ARTWORK")
    bun:SetTexture((ns.MEDIA or "Interface\\AddOns\\LeelUI\\media\\") .. "bunny")
    bun:SetSize(24, 24); bun:SetPoint("LEFT", f, "LEFT", 5, 0)
    f.fs = ns.LWrap(f:CreateFontString(nil, "OVERLAY"))
    if ns.Font then
        f.fs:Hide(); f.fs = ns.Font(f, 12, { 0.227, 0.133, 0.157 })
    else
        f.fs:SetFont(STANDARD_TEXT_FONT, 12, ""); f.fs:SetTextColor(0.227, 0.133, 0.157)
    end
    f.fs:SetShadowColor(0, 0, 0, 0)
    f.fs:SetPoint("LEFT", bun, "RIGHT", 6, 0)
    f.fs:SetJustifyH("LEFT"); f.fs:SetWordWrap(true)
    f.fs:SetWidth(240)
    f:Hide()
    bubble = f
    return f
end

-- 받침에 맞는 조사 (힘이 / 민첩이 / 체력이 · 마나가)
local function Josa(word, withJong, noJong)
    local last = word:match("[\128-\255]+$") or ""
    local b1, b2, b3 = last:byte(-3, -1)
    if b1 and b1 >= 0xEA and b1 <= 0xED then
        local code = ((b1 % 16) * 4096) + ((b2 % 64) * 64) + (b3 % 64)
        if code >= 0xAC00 and code <= 0xD7A3 then
            return word .. (((code - 0xAC00) % 28 ~= 0) and withJong or noJong)
        end
    end
    return word .. withJong
end

local function Names(list, n)
    local out = {}
    for i = 1, math.min(n or 2, #list) do out[#out + 1] = STAT_NAME[list[i].k] or list[i].k end
    return table.concat(out, " · ")
end

-- 영어 말 (영어 모드)
local function EnNames(list, n)
    local out = {}
    for i = 1, math.min(n or 2, #list) do out[#out + 1] = STAT_EN[list[i].k] or list[i].k end
    return table.concat(out, " · ")
end
local function TalkEn(res, role, slotName, oneLine)
    local RED, GRN, GRY = "|cffc0392b", "|cff2e8b3a", "|cff9a7f84"
    local G = res.gains and #res.gains > 0 and EnNames(res.gains, 2) or nil
    local L = res.losses and #res.losses > 0 and EnNames(res.losses, 2) or nil
    slotName = ns.L(slotName); role = ns.L(role or "")
    local lines = {}
    local function add(t) lines[#lines + 1] = t end
    if res.kind == "twohand" then
        add("You're holding a two-hand weapon,"); add(GRY .. "so an off-hand alone is hard to compare.|r")
        return lines
    elseif res.kind == "cant" then
        local r = res.reason or ""
        local lv = r:match("(%d+)")
        if lv and (r:find("레벨") or r:lower():find("level")) then add("Can't wear it yet. Equip it at level " .. lv .. "!")
        else add("Can't wear it: " .. RED .. r .. "|r"); add("Sell it to a vendor!") end
        return lines
    elseif res.kind == "empty" then
        add("Your " .. slotName:lower() .. " slot is empty. Equip it now!")
    elseif res.kind == "up" then
        add(G and ("Oh! More " .. GRN .. G .. "|r, it's better.") or ("Oh! Better than your current " .. slotName:lower() .. "."))
        add(L and ("A little less " .. RED .. L .. "|r, but equip it!") or "Equip it now!")
    elseif res.kind == "down" then
        add(L and ("Less " .. RED .. L .. "|r, not worth it.") or "Your current one is better.")
        add(G and ("More " .. GRN .. G .. "|r, but keep your current one.") or "Keep your current one.")
    else
        if G and L then add("More " .. GRN .. G .. "|r, less " .. RED .. L .. "|r.") end
        add("About the same. Pick what you like.")
    end
    if res.unusedList and #res.unusedList > 0 then
        add(GRY .. EnNames(res.unusedList, 2) .. " barely matter for " .. role .. ".|r")
    end
    if res.effect then add(GRY .. "Check special effects yourself.|r") end
    return lines
end

local function Say(res)
    if ns.EnOn and ns.EnOn() then
        return table.concat(TalkEn(res, ROLE_NAME[Role()] or "", res.slot and SLOT_NAME[res.slot] or "gear"), "\n")
    end
    local slotName = res.slot and SLOT_NAME[res.slot] or "지금 장비"
    local fx = res.effect and "\n특수 효과는 직접 봐 줘" or ""
    local roleName = ROLE_NAME[Role()] or ""
    local unusedNote = ""
    if res.unusedList and #res.unusedList > 0 then
        unusedNote = "\n|cff8a7a76" .. Josa(Names(res.unusedList, 2), "은", "는") .. " " .. roleName .. "에겐 거의 안 써|r"
    end
    if res.kind == "cant" then
        local r = res.reason or ""
        local lv = r:match("(%d+)")
        if lv and r:find("레벨") then return ns.L("아직 못 껴. %s레벨이 되면 끼자!"):format(lv) end
        return ns.L("이건 |cffc0392b%s|r 때문에 못 껴.\n상점에 팔자!"):format(r)
    elseif res.kind == "empty" then
        return ns.L("%s 칸이 비어 있어. 바로 끼자!"):format(slotName) .. fx
    elseif res.kind == "twohand" then
        return "지금 양손 무기를 들고 있어서\n보조 손만으로는 비교가 어려워"
    end
    local G = (#res.gains > 0) and Names(res.gains, 2) or nil
    local L = (#res.losses > 0) and Names(res.losses, 2) or nil
    local txt
    if res.kind == "up" then
        txt = (G and ("|cff2e8b3a" .. Josa(G, "이", "가") .. "|r 늘어서 더 좋아.") or "지금 거보다 좋아.")
        txt = txt .. (L and ("\n" .. Josa(L, "은", "는") .. " 조금 줄지만 바로 끼자") or "\n바로 끼자")
    elseif res.kind == "down" then
        txt = (L and ("|cffc0392b" .. Josa(L, "이", "가") .. "|r 줄어서 손해야.") or "지금 거가 더 나아.")
        txt = txt .. (G and ("\n" .. Josa(G, "은", "는") .. " 늘지만 지금 거 그대로 쓰자") or "\n지금 거 그대로 쓰자")
    else
        if G and L then txt = Josa(G, "은", "는") .. " 늘고 " .. Josa(L, "은", "는") .. " 줄어.\n비슷해, 취향대로 골라"
        else txt = "비슷해. 취향대로 골라" end
    end
    return txt .. unusedNote .. fx
end

ns.GearSay = Say

local function ShowBubble(tt, res)
    if not DB().bubble then return end
    local f = MakeBubble()
    f.fs:SetText(Say(res))
    local w, h = 160, 14
    pcall(function() w = f.fs:GetStringWidth(); h = f.fs:GetStringHeight() end)
    if type(w) ~= "number" or (issecretvalue and issecretvalue(w)) then w = 160 end
    if type(h) ~= "number" or (issecretvalue and issecretvalue(h)) then h = 14 end
    f:SetSize(math.min(w, 240) + 46, math.max(30, h + 14))
    f:ClearAllPoints()
    f:SetPoint("BOTTOMLEFT", tt, "TOPLEFT", 0, 6)
    f.owner = tt
    f:Show()
end

local function HideBubble(tt)
    if bubble and (not tt or bubble.owner == tt) then bubble:Hide() end
end

-- 툴팁 안 토끼 말풍선 (점수 · 숫자 없이 반말 조언)
--   툴팁에 빈 줄을 몇 개 만들어 자리를 잡고, 그 위에 토끼 + 연분홍 말풍선을 얹어요
local MEDIA = ns.MEDIA or "Interface\\AddOns\\LeelUI\\media\\"
local TXT = { 0.227, 0.133, 0.157 }
local RED, GRN, GRY = "|cffc0392b", "|cff2e8b3a", "|cff9a7f84"
local LINE_H = 14

local pads = {}       -- 툴팁마다 말풍선 하나
local PlacePad
local function Pad(tt)
    local p = pads[tt]
    if p then return p end
    p = CreateFrame("Frame", nil, UIParent)
    p:SetFrameStrata("TOOLTIP")
    -- 아까처럼: 연분홍 둥근 판 하나, 토끼는 판 안 왼쪽
    p.box = CreateFrame("Frame", nil, p)
    p.box:SetAllPoints(p)
    if ns.RoundRect then ns.RoundRect(p.box, 10, { 1, 0.953, 0.965 }, "BACKGROUND", 0, 0)
    else local t = p.box:CreateTexture(nil, "BACKGROUND"); t:SetAllPoints(); t:SetColorTexture(1, 0.953, 0.965, 1) end
    -- 말풍선 꼬리: 오른쪽 아래, 툴팁 모서리의 토끼 쪽으로 (45도 돌린 네모)
    p.tail = p.box:CreateTexture(nil, "BACKGROUND", nil, 1)
    p.tail:SetTexture("Interface\\Buttons\\WHITE8X8"); p.tail:SetSize(10, 10)
    p.tail:SetVertexColor(1, 0.953, 0.965, 1)
    pcall(p.tail.SetRotation, p.tail, math.rad(45))
    p.tail:SetPoint("CENTER", p.box, "BOTTOMRIGHT", -12, 1)
    -- 줄마다 글씨 하나씩 (여러 줄 한 글씨는 잘려 보여서)
    p.rows = {}
    for i = 1, 7 do
        local fs = ns.Font and ns.Font(p.box, 12, TXT) or p.box:CreateFontString(nil, "OVERLAY", "GameTooltipText")
        fs:SetJustifyH("LEFT"); fs:SetWordWrap(false); fs:SetShadowColor(0, 0, 0, 0)
        fs:SetTextColor(TXT[1], TXT[2], TXT[3])
        fs:SetPoint("TOPLEFT", p.box, "TOPLEFT", 11, -6 - (i - 1) * LINE_H)
        fs:SetPoint("RIGHT", p.box, "RIGHT", -6, 0)
        fs:Hide()
        p.rows[i] = fs
    end
    p.role = ns.Font and ns.Font(p.box, 10, { 0.6, 0.5, 0.52 }) or p.box:CreateFontString(nil, "OVERLAY", "GameTooltipTextSmall")
    p.role:SetShadowColor(0, 0, 0, 0)
    p.role:SetPoint("TOPRIGHT", p.box, "TOPRIGHT", -8, -7)
    p.meas = ns.Font and ns.Font(p, 12, TXT) or p:CreateFontString(nil, "OVERLAY", "GameTooltipText")
    p.meas:Hide()
    -- 툴팁이 커지거나 옮겨지면 자리 다시 보기 (0.1초마다)
    p:SetScript("OnUpdate", function(self, e)
        self.t = (self.t or 0) + e
        if self.t < 0.1 then return end
        self.t = 0; PlacePad(self)
    end)
    p:Hide()
    local function Reset()
        p:Hide()
        if p.minW then pcall(tt.SetMinimumWidth, tt, 0); p.minW = nil end
    end
    tt:HookScript("OnHide", Reset)
    pcall(tt.HookScript, tt, "OnTooltipCleared", Reset)
    pads[tt] = p
    return p
end

local function Width(p, line)
    p.meas:SetText(line)
    local w = 120
    pcall(function() local x = p.meas:GetStringWidth(); if type(x) == "number" and not (issecretvalue and issecretvalue(x)) then w = x end end)
    return w
end

-- 상황별 토끼 말 (첫 줄은 굵은 결론)
local function Talk(res)
    if ns.EnOn and ns.EnOn() then return TalkEn(res, ROLE_NAME[Role()] or "", res.slot and SLOT_NAME[res.slot] or "gear") end
    local role = ROLE_NAME[Role()] or ""
    local slotName = res.slot and SLOT_NAME[res.slot] or "장비"
    local G = res.gains and #res.gains > 0 and Names(res.gains, 2) or nil
    local L = res.losses and #res.losses > 0 and Names(res.losses, 2) or nil
    local lines = {}
    local function add(t) lines[#lines + 1] = t end
    if res.kind == "cant" then
        local r = res.reason or ""
        local lv = r:match("(%d+)")
        if lv and r:find("레벨") then
            add("아직 못 껴. " .. lv .. "레벨이 되면 끼자!")
        else
            local cname = UnitClass("player") or ""
            if r:find(":") or #r > 18 then add(RED .. r .. "|r 때문에 못 껴.")
            else add(Josa(cname, "은", "는") .. " " .. RED .. Josa(r, "을", "를") .. "|r 못 입어.") end
            add("상점에 팔자!")
        end
        return lines
    elseif res.kind == "empty" then
        add(Josa(slotName, "이", "가") .. " 비어 있어. 바로 끼자!")
    elseif res.kind == "up" then
        add(G and ("오! " .. GRN .. Josa(G, "이", "가") .. "|r 늘어서 더 좋아.") or ("오! 지금 " .. slotName .. "보다 좋아."))
        add(L and (RED .. Josa(L, "은", "는") .. "|r 조금 줄지만 바로 끼자!") or "바로 끼자!")
    elseif res.kind == "down" then
        add(L and (RED .. Josa(L, "이", "가") .. "|r 줄어서 손해야.") or "지금 거가 더 나아.")
        add(G and (GRN .. Josa(G, "은", "는") .. "|r 늘지만 지금 거 그대로 쓰자") or "지금 거 그대로 쓰자")
    else
        if G and L then add(GRN .. Josa(G, "은", "는") .. "|r 늘고 " .. RED .. Josa(L, "은", "는") .. "|r 줄어.") end
        add("비슷비슷해. 편한 걸로 골라.")
    end
    if res.unusedList and #res.unusedList > 0 then
        add(GRY .. Josa(Names(res.unusedList, 2), "은", "는") .. " " .. role .. "엔 거의 안 써.|r")
    end
    if res.effect then add(GRY .. "특수 효과는 직접 봐 줘.|r") end
    return lines
end

-- 말풍선 자리: 보통은 툴팁 위 · 위에 자리가 없으면(긴 툴팁이 화면 위에 붙을 때) 툴팁 아래로 · 둘 다 없으면 옆으로
local function Num(v) return type(v) == "number" and not (issecretvalue and issecretvalue(v)) and v or nil end
PlacePad = function(p)
    local tt = p.tt
    if not tt then return end
    local ok, top, bot, left, right = pcall(function() return tt:GetTop(), tt:GetBottom(), tt:GetLeft(), tt:GetRight() end)
    top, bot, left, right = ok and Num(top), ok and Num(bot), ok and Num(left), ok and Num(right)
    -- 기본은 예전처럼 툴팁 위 · 위가 화면에 막히면 오른쪽으로 (비교 툴팁이 오른쪽에 있으면 그 바깥) · 그래도 안 되면 왼쪽 → 아래
    local side, anchor = "up", tt
    if top and bot and right and left then
        local k = (tt:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
        local pw, ph = (p:GetWidth() or 200) + 24, (p:GetHeight() or 30) + 26
        local sw, sh = UIParent:GetWidth() or 1024, UIParent:GetHeight() or 768
        if top * k + ph > sh then
            -- 오른쪽 · 왼쪽에 붙은 비교 툴팁(장착) 찾기
            local rA, rX, lA, lX = tt, right * k, tt, left * k
            for _, n in ipairs({ "ShoppingTooltip1", "ShoppingTooltip2" }) do
                local st = _G[n]
                if st and st:IsShown() then
                    local okS, sl, sr = pcall(function() return st:GetLeft(), st:GetRight() end)
                    sl, sr = okS and Num(sl), okS and Num(sr)
                    if sl and sr then
                        local ks = (st:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
                        if sl * ks >= right * k - 8 and sr * ks > rX then rA, rX = st, sr * ks end
                        if sr * ks <= left * k + 8 and sl * ks < lX then lA, lX = st, sl * ks end
                    end
                end
            end
            if rX + pw <= sw then side, anchor = "right", rA
            elseif lX - pw >= 0 then side, anchor = "left", lA
            else side = "down" end
        end
    end
    if side == p.side and anchor == p.anchor then return end
    p.side, p.anchor = side, anchor
    p:ClearAllPoints(); p.tail:ClearAllPoints(); p.tail:Show()
    if side == "up" then
        -- 툴팁 오른쪽 위 모서리의 토끼가 말하는 것처럼: 말풍선 오른쪽 아래를 그 토끼 위에
        p:SetPoint("BOTTOMRIGHT", tt, "TOPRIGHT", 8, 22)
        p.tail:SetPoint("CENTER", p.box, "BOTTOMRIGHT", -12, 1)
    elseif side == "down" then
        p:SetPoint("TOPRIGHT", tt, "BOTTOMRIGHT", 8, -12)
        p.tail:SetPoint("CENTER", p.box, "TOPRIGHT", -12, -1)
    elseif side == "left" then
        p:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -10, -6)
        p.tail:SetPoint("CENTER", p.box, "TOPRIGHT", 1, -12)
    else
        p:SetPoint("TOPLEFT", anchor, "TOPRIGHT", anchor == tt and 16 or 10, anchor == tt and 8 or -6)
        p.tail:SetPoint("CENTER", p.box, "TOPLEFT", -1, -10)
    end
    if anchor ~= tt then p.tail:Hide() end   -- 비교 툴팁 바깥에 붙을 땐 꼬리 없이
end

-- 툴팁 바로 위에 토끼 + 말풍선 (툴팁 안에는 아무것도 안 넣어요)
local function AddLines(tt, res)
    local lines
    if res.kind == "twohand" and not (ns.EnOn and ns.EnOn()) then
        lines = { "지금 양손 무기를 들고 있어서", GRY .. "보조 손만으로는 비교가 어려워.|r" }
    else
        lines = Talk(res)
    end
    local p = Pad(tt)
    for i, fs in ipairs(p.rows) do
        if lines[i] then fs:SetText(lines[i]); fs:Show() else fs:SetText(""); fs:Hide() end
    end
    local roleTag = ""      -- 역할 표시는 빼요 (회색 줄 "근접 딜엔 거의 안 써"로 충분)
    p.role:SetText(roleTag)
    local maxW = 0
    for i, l in ipairs(lines) do maxW = math.max(maxW, Width(p, l) + ((i == 1 and roleTag ~= "") and 64 or 0)) end
    p:SetSize(11 + maxW + 12, math.max(26, #lines * LINE_H + 11))
    p.tt = tt; p.side = nil; p.anchor = nil
    PlacePad(p)
    p:Show()
end

ns.GearAddLines = AddLines

local function OnItem(tt, data)
    if pads[tt] then pads[tt]:Hide() end
    if not DB().on then return end
    if tt ~= GameTooltip and tt ~= _G.ItemRefTooltip then return end
    local ok, _, link = pcall(tt.GetItem, tt)
    if not ok or type(link) ~= "string" then return end
    local okJ, res = pcall(Judge, link, data)
    if not okJ or not res then return end
    pcall(AddLines, tt, res)
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItem)
end


-- 장비를 바꾸면 점수 다시 계산
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
ev:RegisterEvent("CHARACTER_POINTS_CHANGED")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "TRAIT_CONFIG_UPDATED",
                     "SKILL_LINES_CHANGED", "LEARNED_SPELL_IN_TAB", "PLAYER_LEVEL_UP" }) do
    pcall(ev.RegisterEvent, ev, e)
end
-- 특성을 바꾸면 자동 역할도 바로 다시 짐작 (장비 비교 · BiS · 주사위 추천이 다 같이 따라가요)
ev:SetScript("OnEvent", function(_, e)
    if e == "PLAYER_LOGIN" and ns.db then DB() end   -- 캐릭터별 역할 저장을 접속하자마자 걸어 둬요
    wipe(cache); wCache = nil; ns.GearRoleForget()
end)

----------------------------------------------------------------------
-- 명령: /장비  역할 탱커|근접|원거리|주문|힐러|자동 · 끄기 · 켜기 · 토끼
----------------------------------------------------------------------
local ROLE_IN = { ["탱커"] = "tank", ["탱"] = "tank", ["근접"] = "melee", ["원거리"] = "ranged", ["주문"] = "caster",
    ["딜러"] = "caster", ["힐러"] = "healer", ["힐"] = "healer", tank = "tank", melee = "melee", ranged = "ranged",
    caster = "caster", healer = "healer" }
local function P(m) print(ns.L("|cfff2b3c2[르엘 장비]|r ") .. ns.L(m)) end
function ns.GearSetRole(r)
    DB().role = r; wipe(cache); wCache = nil
    P("이제 " .. (r and ROLE_NAME[r] or ("자동 (" .. (ROLE_NAME[GuessRole()] or "") .. ")")) .. " 기준으로 비교해요.")
end
SLASH_LEELGEAR1 = "/장비"
SLASH_LEELGEAR2 = "/lgear"
SlashCmdList.LEELGEAR = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, arg = msg:match("^(%S*)%s*(.-)$")
    if cmd == "역할" or cmd == "role" then
        if arg == "자동" or arg == "auto" or arg == "" then ns.GearSetRole(nil)
        elseif ROLE_IN[arg] then ns.GearSetRole(ROLE_IN[arg])
        else P("예: /장비 역할 힐러  (탱커 · 근접 · 원거리 · 주문 · 힐러 · 자동)") end
    elseif cmd == "끄기" or cmd == "off" then DB().on = false; P("장비 비교를 껐어요.")
    elseif cmd == "켜기" or cmd == "on" then DB().on = true; P("장비 비교를 켰어요.")
    else
        P("지금: " .. (DB().on and "켜짐" or "꺼짐") .. " · " .. (ROLE_NAME[Role()] or "") .. " 기준" .. (DB().role and "" or " (자동)"))
        print(ns.L("  /장비 역할 힐러  — 탱커 · 근접 · 원거리 · 주문 · 힐러 · 자동"))
        print(ns.L("  /장비 끄기 · 켜기"))
    end
end

----------------------------------------------------------------------
-- 모자 보이기 / 숨기기: 캐릭터 창 머리 칸 오른쪽 위 작은 단추
----------------------------------------------------------------------
do
    local function HelmShown()
        if ShowingHelm then local ok, v = pcall(ShowingHelm); if ok then return v and true or false end end
    end
    local function MakeHelmButton()
        local slot = _G.CharacterHeadSlot
        if not slot or slot.leelHelm then return end
        if not ShowHelm then return end   -- 이 게임 판에 모자 숨기기가 없으면 단추도 안 만들어요
        local b = CreateFrame("Button", nil, slot)
        b:SetSize(20, 20); b:SetPoint("CENTER", slot, "TOPRIGHT", -2, -2)
        b:SetFrameLevel(slot:GetFrameLevel() + 5)
        local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetTexture(ns.MEDIA .. "circle"); bg:SetAllPoints()
        bg:SetVertexColor(0.11, 0.07, 0.07, 0.95)
        local rim = b:CreateTexture(nil, "BORDER"); rim:SetTexture(ns.MEDIA .. "circle"); rim:SetPoint("TOPLEFT", -1.5, 1.5); rim:SetPoint("BOTTOMRIGHT", 1.5, -1.5)
        rim:SetVertexColor(1, 0.561, 0.639, 1)
        local ic = b:CreateTexture(nil, "ARTWORK"); ic:SetTexture("Interface\\Icons\\INV_Helmet_03")
        ic:SetPoint("TOPLEFT", 2, -2); ic:SetPoint("BOTTOMRIGHT", -2, 2); ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local m = b:CreateMaskTexture(); m:SetTexture(ns.MEDIA .. "circle", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); m:SetAllPoints(ic); ic:AddMaskTexture(m)
        local slash = b:CreateTexture(nil, "OVERLAY"); slash:SetTexture(ns.WHITE); slash:SetSize(22, 2.4)
        slash:SetPoint("CENTER"); slash:SetRotation(math.rad(-45)); slash:SetVertexColor(1, 0.42, 0.5, 1)
        local function Paint()
            local on = HelmShown()
            if on == nil then on = true end
            ic:SetDesaturated(not on); ic:SetAlpha(on and 1 or 0.55); slash:SetShown(not on)
            rim:SetVertexColor(on and 1 or 0.55, on and 0.561 or 0.5, on and 0.639 or 0.52, 1)
        end
        b:SetScript("OnClick", function()
            local on = HelmShown(); if on == nil then on = true end
            local ok, err = pcall(ShowHelm, not on)
            if not ok then print("|cfff2b3c2[르엘 모자]|r 바꾸기 실패: " .. tostring(err)) end
            C_Timer.After(0.1, Paint)
            C_Timer.After(1.2, function()
                Paint()
                local now = HelmShown()
                if now == on then
                    print("|cfff2b3c2[르엘 모자]|r 눌렀는데 그대로예요 (전: " .. tostring(on) .. " · 지금: " .. tostring(now) .. ") · 이 게임 판에서는 서버가 모자 숨기기를 막는 것 같아요")
                end
            end)
        end)
        b:SetScript("OnEnter", function(s)
            GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
            ns.TAdd(GameTooltip, HelmShown() == false and "모자 보이기" or "모자 숨기기", 1, 0.84, 0.88)
            ns.TAdd(GameTooltip, "누르면 머리 장비를 캐릭터에서 보이게 / 안 보이게", 0.75, 0.68, 0.66)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:SetScript("OnShow", Paint)
        slot.leelHelm = b
        Paint()
    end
    local hev = CreateFrame("Frame")
    hev:RegisterEvent("PLAYER_LOGIN")
    pcall(hev.RegisterEvent, hev, "PLAYER_FLAGS_CHANGED")
    hev:SetScript("OnEvent", function(_, e)
        local slot = _G.CharacterHeadSlot
        if e ~= "PLAYER_LOGIN" then if slot and slot.leelHelm then slot.leelHelm:GetScript("OnShow")() end return end
        C_Timer.After(1, MakeHelmButton)
        if _G.CharacterFrame then _G.CharacterFrame:HookScript("OnShow", MakeHelmButton) end
    end)
    SLASH_LEELHELM1 = "/모자"
    SlashCmdList.LEELHELM = function()
        if not ShowHelm then print(ns.L("|cfff2b3c2[르엘]|r 이 게임 판에는 모자 숨기기 기능이 없어요")) return end
        local on = HelmShown(); if on == nil then on = true end
        pcall(ShowHelm, not on)
        print(ns.L("|cfff2b3c2[르엘]|r 모자 " .. (on and "숨겼어요" or "보이게 했어요")))
    end
end

-- /르엘역할 : 역할을 어떻게 짐작했는지 보여 줘요 (자동이 틀릴 때 확인용)
SLASH_LEELROLE1 = "/르엘역할"; SLASH_LEELROLE2 = "/leelrole"
SlashCmdList.LEELROLE = function(msg)
    local cls = ClassTag()
    local out = {}
    local sr, sn = SpecRole(cls)
    out[#out + 1] = "전문화: " .. tostring(sn) .. " → " .. tostring(sr)
    if GetNumTalentTabs then
        for i = 1, (GetNumTalentTabs() or 0) do
            local pts = 0
            if GetNumTalents and GetTalentInfo then
                for j = 1, (GetNumTalents(i) or 0) do
                    local okT, _, _, _, _, rank = pcall(GetTalentInfo, i, j)
                    if okT and type(rank) == "number" then pts = pts + rank end
                end
            end
            local r = { pcall(GetTalentTabInfo or function() end, i) }
            out[#out + 1] = ("특성 %d: 합 %d · 탭 %s %s %s %s %s"):format(i, pts, tostring(r[2]), tostring(r[3]), tostring(r[4]), tostring(r[5]), tostring(r[6]))
        end
    else
        out[#out + 1] = "특성 탭 함수 없음"
    end
    do
        local tp = TraitTreePoints()
        out[#out + 1] = "특성 나무별 점수 (왼쪽 · 가운데 · 오른쪽): " .. (tp and (tp[1] .. " / " .. tp[2] .. " / " .. tp[3]) or "못 읽음")
    end
    -- 자세히 보기: /르엘역할 자세히
    if (msg or ""):find("자세히") then pcall(function()
        local function has(n) local t = _G; for part in n:gmatch("[^%.]+") do t = type(t) == "table" and t[part] or nil end; return t ~= nil and "O" or "X" end
        out[#out + 1] = "함수: CT " .. has("C_ClassTalents") .. " · Tr " .. has("C_Traits") .. " · 탭수 " .. has("GetNumTalentTabs") ..
            " · 남은점 " .. has("GetUnspentTalentPoints") .. " · 그룹 " .. has("GetActiveTalentGroup") .. " · 전문화수 " .. tostring(GetNumSpecializations and GetNumSpecializations()) ..
            " · 창 " .. (PlayerTalentFrame and "PTF " or "") .. (ClassTalentFrame and "CTF " or "") .. (PlayerSpellsFrame and "PSF " or "") .. (TalentFrame and "TF" or "")
        local CT, TR = C_ClassTalents, C_Traits
        if not (CT and TR and CT.GetActiveConfigID) then return end
        local cfg = CT.GetActiveConfigID()
        local ci = cfg and TR.GetConfigInfo and TR.GetConfigInfo(cfg)
        out[#out + 1] = "설정 " .. tostring(cfg) .. " · 나무 " .. (ci and ci.treeIDs and table.concat(ci.treeIDs, ",") or "없음")
        for _, tree in ipairs((ci and ci.treeIDs) or {}) do
            local nodes = TR.GetTreeNodes(tree) or {}
            local sum, act, minX, maxX = 0, 0, 1e9, -1e9
            local bySub, byX, names = {}, {}, {}
            for _, nid in ipairs(nodes) do
                local n = TR.GetNodeInfo(cfg, nid)
                if n then
                    if n.posX then minX = math.min(minX, n.posX); maxX = math.max(maxX, n.posX) end
                    local r = n.activeRank or n.currentRank or 0
                    if r > 0 then
                        act = act + 1; sum = sum + r
                        local sk = tostring(n.subTreeID or "-"); bySub[sk] = (bySub[sk] or 0) + r
                        local xk = n.posX and math.floor(n.posX / 1000) or -1; byX[xk] = (byX[xk] or 0) + r
                        if #names < 4 and n.activeEntry and n.activeEntry.entryID and TR.GetEntryInfo then
                            local e = TR.GetEntryInfo(cfg, n.activeEntry.entryID)
                            local d = e and e.definitionID and TR.GetDefinitionInfo and TR.GetDefinitionInfo(e.definitionID)
                            local sp = d and (d.spellID or d.overriddenSpellID)
                            local nm = sp and ((C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(sp)) or (GetSpellInfo and GetSpellInfo(sp)))
                            names[#names + 1] = tostring(nm or sp)
                        end
                    end
                end
            end
            local sub, xs = {}, {}
            for k, v in pairs(bySub) do sub[#sub + 1] = k .. "=" .. v end
            for k, v in pairs(byX) do xs[#xs + 1] = k .. "=" .. v end
            table.sort(xs)
            out[#out + 1] = ("나무 %s: 칸 %d · 찍은 칸 %d · 점수 %d · x %s~%s"):format(tostring(tree), #nodes, act, sum, tostring(minX), tostring(maxX))
            out[#out + 1] = "  하위 나무별 " .. (#sub > 0 and table.concat(sub, " ") or "없음") .. " · 가로(천 단위)별 " .. (#xs > 0 and table.concat(xs, " ") or "없음")
            if #names > 0 then out[#out + 1] = "  찍은 예: " .. table.concat(names, ", ") end
        end
    end) end
    out[#out + 1] = "지금 역할: " .. tostring(Role()) .. (DB().role and " (직접 고름)" or " (자동)")
    for _, l in ipairs(out) do print("|cfff2b3c2[르엘 장비]|r " .. l) end
end

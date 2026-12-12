-- LeelUI / CharItem.lua
-- 캐릭터 창 C1 + C2
--   C1: 장비 칸 위에 템 레벨 · ★ 내 BiS · 「마」 마부 빠짐 · 내구도 막대 (살펴보기 창엔 템 레벨 · 마부만)
--       칸에 마우스를 올리면 툴팁 아래에 마부 · 수리 · BiS 한 줄씩
--   C2: 캐릭터 창 오른쪽 「내 장비 점검」 · 르엘 점수 · 적중 · 마부 · 수리 · 다음 업그레이드
-- 끄기: 허브 [르엘 BiS] 쪽 「캐릭터 창 표시」 · 「내 장비 점검」

local ADDON, ns = ...
local L = function(s) return ns.L and ns.L(s) or s end

local CI = {}
ns.CharItem = CI
-- 12.x 는 GetItemInfo 가 C_Item 안으로 옮겨졌어요
function CI.II(x)
    local f = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
    if not f or not x then return nil end
    return f(x)
end

function CI.DB()
    ns.db.charItem = ns.db.charItem or {}
    local d = ns.db.charItem
    if d.slots == nil then d.slots = true end
    if d.panel3 == nil then d.panel3 = true; d.panel = true end   -- 토끼 탭은 다시 기본 켜짐
    return d
end

-- 칸 이름 → 번호
CI.SLOTS = {
    Head = 1, Neck = 2, Shoulder = 3, Back = 15, Chest = 5, Wrist = 9, Hands = 10, Waist = 6, Legs = 7, Feet = 8,
    Finger0 = 11, Finger1 = 12, Trinket0 = 13, Trinket1 = 14, MainHand = 16, SecondaryHand = 17, Ranged = 18,
}
CI.ENCH = { [2] = true, [15] = true, [5] = true, [9] = true, [10] = true, [8] = true, [16] = true, [17] = true }   -- 포에버: 목 · 보조 손도 마부 돼요 (반지 · 머리 · 다리 · 어깨는 안 돼요)
CI.KO = { [1] = "머리", [2] = "목", [3] = "어깨", [15] = "등", [5] = "가슴", [9] = "손목", [10] = "손", [6] = "허리", [7] = "다리", [8] = "발",
    [11] = "반지", [12] = "반지", [13] = "장신구", [14] = "장신구", [16] = "무기", [17] = "보조", [18] = "원거리" }
CI.GOLD = { 1, 0.82, 0 }
CI.DIM = { 0.62, 0.56, 0.48 }

----------------------------------------------------------------------
-- 템 정보
----------------------------------------------------------------------
function CI.Level(link)
    if not link then return nil end
    local lv
    if C_Item and C_Item.GetDetailedItemLevelInfo then
        local ok, v = pcall(C_Item.GetDetailedItemLevelInfo, link)
        if ok then lv = v end
    end
    if not lv and GetDetailedItemLevelInfo then
        local ok, v = pcall(GetDetailedItemLevelInfo, link)
        if ok then lv = v end
    end
    if not lv then lv = select(4, CI.II(link)) end
    if type(lv) ~= "number" or (issecretvalue and issecretvalue(lv)) then return nil end
    return lv
end
function CI.Quality(link)
    local q = link and select(3, CI.II(link))
    if type(q) ~= "number" then return nil end
    return q
end
-- 마부 번호 (item:아이디:마부:…)
function CI.Enchanted(link)
    if type(link) ~= "string" then return true end
    local e = link:match("item:%d+:(%-?%d*)")
    return e ~= nil and e ~= "" and e ~= "0"
end
-- 이 칸이 마부할 수 있는데 비었나 (보조 손은 방패 · 무기일 때만)
function CI.NeedEnchant(inv, link)
    if not CI.ENCH[inv] or not link then return false end
    return not CI.Enchanted(link)
end
function CI.Durability(inv)
    if not GetInventoryItemDurability then return nil end
    local ok, cur, mx = pcall(GetInventoryItemDurability, inv)
    if not ok or type(cur) ~= "number" or type(mx) ~= "number" or mx <= 0 then return nil end
    return cur / mx
end

----------------------------------------------------------------------
-- C1: 칸 위 표시
----------------------------------------------------------------------
function CI.Deco(btn)
    if btn.leelCI then return btn.leelCI end
    local o = CreateFrame("Frame", nil, btn)
    o:SetAllPoints(btn); o:SetFrameLevel(btn:GetFrameLevel() + 5)
    o.lv = o:CreateFontString(nil, "OVERLAY"); o.lv:SetFont(ns.FONT, 12, "OUTLINE"); o.lv:SetPoint("BOTTOMLEFT", 2, 2)
    o.star = o:CreateFontString(nil, "OVERLAY"); o.star:SetFont(ns.FONT, 13, "OUTLINE"); o.star:SetPoint("TOPRIGHT", 0, 1)
    o.star:SetText("★"); o.star:SetTextColor(1, 0.82, 0)
    o.en = CreateFrame("Frame", nil, o); o.en:SetSize(14, 12); o.en:SetPoint("TOPLEFT", -2, 3)
    o.en.bg = o.en:CreateTexture(nil, "ARTWORK"); o.en.bg:SetAllPoints(); o.en.bg:SetColorTexture(0.69, 0.09, 0.09, 1)
    o.en.t = o.en:CreateFontString(nil, "OVERLAY"); o.en.t:SetFont(ns.FONT, 9, ""); o.en.t:SetPoint("CENTER", 0, 0); o.en.t:SetText(L("마"))
    o.du = o:CreateTexture(nil, "ARTWORK"); o.du:SetColorTexture(0.1, 0.1, 0.1, 0.9); o.du:SetWidth(3)
    o.du:SetPoint("TOPRIGHT", o, "TOPRIGHT", 4, -2); o.du:SetPoint("BOTTOMRIGHT", o, "BOTTOMRIGHT", 4, 2)
    o.duf = o:CreateTexture(nil, "OVERLAY"); o.duf:SetWidth(3); o.duf:SetPoint("BOTTOMLEFT", o.du, "BOTTOMLEFT", 0, 0)
    btn.leelCI = o
    return o
end
function CI.PaintSlot(btn, unit, inv, info)
    local o = CI.Deco(btn)
    local d = CI.DB()
    if not d.slots then o:Hide(); return end
    o:Show()
    local link = GetInventoryItemLink(unit, inv)
    if not link then o.lv:SetText(""); o.star:Hide(); o.en:Hide(); o.du:Hide(); o.duf:Hide(); return end
    local lv = CI.Level(link)
    local q = CI.Quality(link)
    o.lv:SetText(lv and tostring(lv) or "")
    local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c then o.lv:SetTextColor(c.r, c.g, c.b) else o.lv:SetTextColor(1, 1, 1) end
    o.en:SetShown(CI.NeedEnchant(inv, link))
    local mine = unit == "player"
    o.star:SetShown(mine and info and info.slots[inv] and info.slots[inv].on and info.slots[inv].target ~= nil or false)
    local du = mine and CI.Durability(inv)
    if du then
        o.du:Show(); o.duf:Show()
        local h = math.max(1, (btn:GetHeight() - 4) * du)
        o.duf:SetHeight(h)
        if du < 0.2 then o.duf:SetColorTexture(0.88, 0.25, 0.25, 1) else o.duf:SetColorTexture(0.35, 0.82, 0.48, 1) end
    else o.du:Hide(); o.duf:Hide() end
end
function CI.PaintChar()
    if not (_G.CharacterFrame and _G.CharacterFrame:IsShown()) then return end
    local info = CI.DB().slots and ns.BiSCharInfo and select(2, pcall(ns.BiSCharInfo)) or nil
    if type(info) ~= "table" then info = nil end
    for name, inv in pairs(CI.SLOTS) do
        local b = _G["Character" .. name .. "Slot"]
        if b then CI.PaintSlot(b, "player", inv, info) end
    end
    CI.PaintPanel()
end
function CI.PaintInspect()
    local f = _G.InspectFrame
    if not (f and f:IsShown()) then return end
    local unit = f.unit or "target"
    for name, inv in pairs(CI.SLOTS) do
        local b = _G["Inspect" .. name .. "Slot"]
        if b then CI.PaintSlot(b, unit, inv, nil) end
    end
end

----------------------------------------------------------------------
-- 툴팁: 내 장비 칸에 올리면 마부 · 수리 · BiS 한 줄씩
----------------------------------------------------------------------
function CI.Tip(tt, unit, inv)
    if unit ~= "player" or not CI.DB().slots or type(inv) ~= "number" then return end
    local link = GetInventoryItemLink("player", inv)
    if not link then return end
    local added
    local function Add(text, r, g, b)
        if not added then tt:AddLine(" "); added = true end
        tt:AddLine(text, r, g, b, true)
    end
    if CI.NeedEnchant(inv, link) then Add(L("마부 없음 · 마부할 수 있는 칸이에요"), 1, 0.44, 0.44) end
    local du = CI.Durability(inv)
    if du and du < 0.3 then Add((L("내구도 %d%% · 수리할 때예요")):format(math.floor(du * 100 + 0.5)), 0.88, 0.25, 0.25) end
    local ok, info = pcall(ns.BiSCharInfo or function() end)
    local s = ok and type(info) == "table" and info.slots[inv]
    if s and s.target then
        if s.on then Add(L("★ 내 BiS 템이에요"), 1, 0.82, 0)
        else
            local nm = CI.II(s.target) or ("#" .. s.target)
            Add((L("BiS · %s · %s")):format(nm, s.src or ""), 1, 0.82, 0)
        end
    end
    if added then tt:Show() end
end

----------------------------------------------------------------------
-- 추천 마부 DB (포에버 · 27 특성 · 칸마다 1순위)
--   값 검증: WoWSims Forever db.json 마부 표 (2026-12-12)
--   자료: timesaver.gg 「WoW Forever Best Enchants for Every Spec」 (2026-12-02 확인 · 능력치 가중치 기준)
--         rankedboost.com 포에버 마부 칸별 표 (목 · 장갑 · 무기 값)
--   no = 지금(12/9 공격대 기준) 구할 곳이 없는 1순위 → alt 로 바꿔 보여 줘요
--   label 은 효과 그대로 (게임 툴팁과 맞춰 보기 쉽게) · kw 는 지금 마부와 같은 쪽인지 볼 글자
----------------------------------------------------------------------
CI.EN = {
    c_agi = { "민첩 +5", kw = "민첩" }, c_def = { "방어도 +70", kw = "방어도" },
    ch_stats = { "모든 능력치 +4", kw = "능력치" }, ch_int = { "지능 +10", kw = "지능" }, ch_sta = { "체력 +10", kw = "체력" },
    w_str = { "힘 +9", kw = "힘" }, w_agi = { "민첩 +9", kw = "민첩" }, w_heal = { "치유 +24 · 주문 +8", kw = "치유" },
    w_sp = { "주문력 +16", kw = "주문" }, w_sta = { "체력 +9", kw = "체력" },
    g_str = { "힘 +15", kw = "힘" }, g_agi = { "민첩 +15", kw = "민첩", no = true, alt = "g_agi2" }, g_agi2 = { "민첩 +10", kw = "민첩" },
    g_heal = { "치유 +35 · 주문 +12", kw = "치유", no = true, alt = "g_haste" },
    g_shadow = { "암흑 피해 +20", kw = "암흑", no = true, alt = "g_haste" }, g_fire = { "화염 피해 +20", kw = "화염", no = true, alt = "g_haste" },
    g_frost = { "냉기 피해 +20", kw = "냉기", no = true, alt = "g_haste" }, g_arcane = { "비전 피해 +20", kw = "비전" }, g_nature = { "자연 피해 +20", kw = "자연" },
    g_haste = { "공격 · 시전 속도 +1%", kw = "속도" },
    b_agi = { "민첩 +7", kw = "민첩" }, b_sta = { "체력 +7", kw = "체력" }, b_spi = { "정신력 +5", kw = "정신력" },
    m_crus = { "성전사 (힘 +100 발동)", kw = "성전사" }, m_strike = { "무기 공격력 +5", kw = "공격력" }, m_agi = { "민첩 +15", kw = "민첩" },
    m_sp = { "주문력 +30", kw = "주문", no = true, alt = "m_int" }, m_heal = { "치유 +55 · 주문 +19", kw = "치유", no = true, alt = "m_int" },
    m_int = { "지능 +22", kw = "지능" },
    t_agi = { "민첩 +25 (양손)", kw = "민첩" }, t_blast = { "주문력 +65 (양손)", kw = "주문" },
    t_sp = { "주문력 +55 (양손)", kw = "주문" }, t_heal = { "치유 +100 · 주문 +34 (양손)", kw = "치유" },
    o_wis = { "지능 +6 · 정신력 +5", kw = "지능" }, o_sta = { "체력 +9", kw = "체력" }, o_spi = { "정신력 +9", kw = "정신력" },
    n_sp = { "주문력 +6", kw = "주문" }, n_heal = { "치유 +11 · 주문 +4", kw = "치유" }, n_str = { "힘 +5", kw = "힘" },
    n_agi = { "민첩 +5", kw = "민첩" }, n_def = { "방어 숙련 +5", kw = "방어" },
}
-- 양손 무기면 바꿔 쓰는 것 / 한손이면 되돌리는 것
CI.TWO = { m_agi = "t_agi", m_sp = "t_blast", m_heal = "t_heal" }   -- 양손 주문력은 주문 폭발(+65)이 강력한 주문력(+55)보다 높아요
CI.ONE = { t_agi = "m_agi", t_blast = "m_crus" }
-- 순서: 등 · 가슴 · 손목 · 손 · 발 · 주무기 · 보조 · 목
CI.ORDER = { 15, 5, 9, 10, 8, 16, 17, 2 }
CI.REC = {
    WARRIOR = { { "c_agi", "ch_stats", "w_str", "g_str", "b_agi", "m_crus", nil, "n_str" }, { "c_agi", "ch_stats", "w_str", "g_str", "b_agi", "m_crus", nil, "n_str" },
        { "c_agi", "ch_stats", "w_agi", "g_agi", "b_agi", "m_crus", "o_sta", "n_def" } },
    PALADIN = { { "c_def", "ch_int", "w_heal", "g_heal", "b_sta", "m_heal", "o_spi", "n_heal" }, { "c_def", "ch_sta", "w_sta", "g_heal", "b_sta", "m_sp", "o_sta", "n_def" },
        { "c_agi", "ch_stats", "w_sp", "g_str", "b_agi", "t_blast", nil, "n_str" } },
    HUNTER = { { "c_agi", "ch_stats", "w_agi", "g_agi", "b_agi", "t_agi", nil, "n_agi" }, { "c_agi", "ch_stats", "w_agi", "g_agi", "b_agi", "t_agi", nil, "n_agi" },
        { "c_agi", "ch_stats", "w_agi", "g_agi", "b_agi", "t_agi", nil, "n_agi" } },
    ROGUE = { { "c_agi", "ch_stats", "w_agi", "g_agi", "b_agi", "m_strike", nil, "n_agi" }, { "c_agi", "ch_stats", "w_agi", "g_agi", "b_agi", "m_crus", nil, "n_agi" },
        { "c_agi", "ch_stats", "w_agi", "g_agi", "b_agi", "m_strike", nil, "n_agi" } },
    PRIEST = { { "c_def", "ch_int", "w_heal", "g_heal", "b_spi", "m_heal", "o_wis", "n_heal" }, { "c_def", "ch_int", "w_heal", "g_heal", "b_spi", "m_heal", "o_wis", "n_heal" },
        { "c_def", "ch_int", "w_sp", "g_shadow", "b_spi", "m_sp", "o_wis", "n_sp" } },
    SHAMAN = { { "c_def", "ch_int", "w_sp", "g_nature", "b_sta", "m_sp", "o_sta", "n_sp" }, { "c_agi", "ch_stats", "w_str", "g_str", "b_agi", "m_crus", nil, "n_str" },
        { "c_def", "ch_int", "w_heal", "g_heal", "b_sta", "m_heal", "o_spi", "n_heal" } },
    MAGE = { { "c_def", "ch_int", "w_sp", "g_arcane", "b_sta", "m_sp", "o_wis", "n_sp" }, { "c_def", "ch_int", "w_sp", "g_fire", "b_sta", "m_sp", "o_wis", "n_sp" },
        { "c_def", "ch_int", "w_sp", "g_frost", "b_sta", "m_sp", "o_wis", "n_sp" } },
    WARLOCK = { { "c_def", "ch_int", "w_sp", "g_shadow", "b_sta", "m_sp", "o_wis", "n_sp" }, { "c_def", "ch_stats", "w_sp", "g_shadow", "b_sta", "m_sp", "o_wis", "n_sp" },
        { "c_def", "ch_int", "w_sp", "g_shadow", "b_sta", "m_sp", "o_wis", "n_sp" } },
    DRUID = { { "c_def", "ch_int", "w_sp", "g_arcane", "b_sta", "m_sp", "o_wis", "n_sp" }, { "c_agi", "ch_stats", "w_agi", "g_agi", "b_agi", "m_crus", nil, "n_str" },
        { "c_def", "ch_stats", "w_heal", "g_heal", "b_spi", "m_heal", "o_wis", "n_heal" } },
}
CI.TREE = {
    WARRIOR = { "무기 전사", "분노 전사", "방어 전사" }, PALADIN = { "신성 성기사", "보호 성기사", "징벌 성기사" },
    HUNTER = { "야수 사냥꾼", "사격 사냥꾼", "생존 사냥꾼" }, ROGUE = { "암살 도적", "전투 도적", "잠행 도적" },
    PRIEST = { "수양 사제", "신성 사제", "암흑 사제" }, SHAMAN = { "정기 주술사", "고양 주술사", "복원 주술사" },
    MAGE = { "비전 마법사", "화염 마법사", "냉기 마법사" }, WARLOCK = { "고통 흑마법사", "악마 흑마법사", "파괴 흑마법사" },
    DRUID = { "조화 드루이드", "야성 드루이드", "회복 드루이드" },
}
-- 지금 내 계열 (특성을 가장 많이 찍은 칸) · 못 읽으면 nil
function CI.Spec()
    local _, tag = UnitClass("player")
    local t = ns.DungeonPre and ns.DungeonPre.Tree and ns.DungeonPre.Tree()
    if not (tag and t and CI.REC[tag] and CI.REC[tag][t]) then return nil end
    return tag, t
end
-- 추천: label · key · 1순위를 못 구해서 바꿨으면 그 1순위 label
function CI.Rec(inv)
    local tag, t = CI.Spec()
    if not tag then return nil end
    for i, v in ipairs(CI.ORDER) do
        if v == inv then
            local k = CI.REC[tag][t][i]
            if not k then return nil end
            -- 주무기: 양손이면 양손 마부 · 한손이면 한손 마부로
            if inv == 16 then
                local link = GetInventoryItemLink("player", 16)
                local instant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
                local ok, _, _, _, loc = pcall(instant, link or 0)
                local two = ok and loc == "INVTYPE_2HWEAPON"
                if two and CI.TWO[k] then k = CI.TWO[k] elseif not two and CI.ONE[k] then k = CI.ONE[k] end
            end
            local e = CI.EN[k]
            if not e then return nil end
            if e.no and e.alt and CI.EN[e.alt] then
                return L(CI.EN[e.alt][1]), e.alt, L(e[1])
            end
            return L(e[1]), k
        end
    end
end
-- 지금 마부가 추천과 같은 쪽인지 (한국어 툴팁 글자로 대충 봐요) · 모르면 nil
function CI.Matches(cur, key)
    local e = key and CI.EN[key]
    if GetLocale() ~= "koKR" or not cur or not e or not e.kw then return nil end
    return cur:find(e.kw, 1, true) ~= nil
end
-- 지금 낀 마부 이름 (툴팁의 마부 줄 · 녹색) · 못 읽으면 nil
function CI.EnchName(inv)
    if not (C_TooltipInfo and C_TooltipInfo.GetInventoryItem and Enum and Enum.TooltipDataLineType) then return nil end
    local want = Enum.TooltipDataLineType.ItemEnchantmentPermanent
    if not want then return nil end
    local ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", inv)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
    for _, ln in ipairs(data.lines) do
        if ln.type == want and type(ln.leftText) == "string" and not (issecretvalue and issecretvalue(ln.leftText)) then
            local s = ln.leftText:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            s = s:gsub("^마법부여:%s*", ""):gsub("^Enchanted:%s*", "")
            return s
        end
    end
end
function CI.Copy(text)
    local open = (ChatFrameUtil and ChatFrameUtil.OpenChat) or _G.ChatFrame_OpenChat
    if open then pcall(open, text) end
end

----------------------------------------------------------------------
-- C2: 「내 장비 점검」 (캐릭터 창 오른쪽)
----------------------------------------------------------------------
function CI.Btn(parent, text, red, w)
    local b = CreateFrame("Button", nil, parent); b:SetSize(w or 40, 18)
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
    b.edge = b:CreateTexture(nil, "BORDER"); b.edge:SetPoint("TOPLEFT", -1, 1); b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    if red then b.bg:SetColorTexture(0.5, 0.08, 0.06, 1); b.edge:SetColorTexture(0.84, 0.65, 0.31, 1)
    else b.bg:SetColorTexture(0.2, 0.2, 0.2, 1); b.edge:SetColorTexture(0.53, 0.53, 0.53, 1) end
    b.t = ns.Font(b, 11, red and CI.GOLD or { 0.93, 0.93, 0.93 }); b.t:SetPoint("CENTER", 0, 0); b.t:SetText(text)
    b:SetScript("OnEnter", function(self) self.bg:SetAlpha(0.75) end)
    b:SetScript("OnLeave", function(self) self.bg:SetAlpha(1); GameTooltip:Hide() end)
    return b
end
function CI.Bar(parent, w, col)
    local bg = parent:CreateTexture(nil, "ARTWORK"); bg:SetSize(w, 8); bg:SetColorTexture(0.16, 0.13, 0.09, 1)
    local f = parent:CreateTexture(nil, "OVERLAY"); f:SetHeight(8); f:SetPoint("LEFT", bg, "LEFT", 0, 0); f:SetColorTexture(col[1], col[2], col[3], 1)
    bg.fill = f
    function bg:Set(p) f:SetWidth(math.max(1, w * math.max(0, math.min(1, p)))) end
    return bg
end
-- 포에버 캐릭터 창 오른쪽 세로 탭 찾기: 이름이 달라서 위치로 찾아요
--   창 오른쪽 바깥에 붙어 있는 · 보이는 · 비슷한 크기 단추들 중 맨 아래
function CI.FindTabs(cf)
    local right = cf:GetRight()
    if not right then return nil end
    CI.tabs = {}
    local best
    local function scan(f, depth)
        for _, c in ipairs({ f:GetChildren() }) do
            -- 잠긴(보호) 프레임은 건드리면 오류라 건너뛰어요
            if not (c.IsForbidden and c:IsForbidden()) then
                pcall(function()
                    local ot = c:GetObjectType()
                    if c ~= CI.tab and c:IsShown() and (ot == "Button" or ot == "CheckButton" or (ot == "Frame" and c:IsMouseEnabled())) then
                        local l, b, w, h = c:GetLeft(), c:GetBottom(), c:GetWidth(), c:GetHeight()
                        if l and b and l >= right - 24 and l <= right + 40 and w >= 24 and w <= 90 and h >= 24 and h <= 100 then
                            CI.tabs[#CI.tabs + 1] = c
                            if not best or b < best:GetBottom() then best = c end
                        end
                    end
                end)
                if depth < 2 then scan(c, depth + 1) end
            end
        end
    end
    scan(cf, 0)
    -- 탭이 캐릭터 창 밖(화면 전체)에 따로 붙어 있을 수도 있어요 · 캐릭터 창 위아래 안쪽만
    if not best and UIParent then
        local top, bot = cf:GetTop() or 0, cf:GetBottom() or 0
        for _, c in ipairs({ UIParent:GetChildren() }) do
            if c ~= cf and not (c.IsForbidden and c:IsForbidden()) then
                local ok, hit = pcall(function()
                    return c:IsShown() and (c:GetLeft() or -1) >= right - 12 and (c:GetLeft() or 0) <= right + 30 and (c:GetTop() or 0) <= top + 5 and (c:GetBottom() or 0) >= bot - 5
                end)
                if ok and hit then
                    scan(c, 1)
                    if not best then pcall(function() if c:GetObjectType() == "Button" and c:GetWidth() <= 80 then best = c end end) end
                end
            end
        end
    end
    if not best then
        for i = 1, 12 do
            local tb = _G["CharacterFrameTab" .. i]
            if tb and tb:IsShown() then best = tb end
        end
    end
    CI.tabFound = best and (best:GetName() or "?") or nil
    return best
end
-- 옆 탭 모양 따라 하기: 그 탭의 그림들 중 아이콘(가장 안쪽 · 정사각 · ARTWORK)만 빼고 복사
function CI.CloneLook(t, src, asSet)
    -- 탭 자신의 그림 + 한 단계 아래 틀의 그림까지 (포에버 탭 테두리가 자식 틀에 있을 수 있어요)
    local regs = {}
    for _, r in ipairs({ src:GetRegions() }) do regs[#regs + 1] = r end
    for _, c in ipairs({ src:GetChildren() }) do
        if not (c.IsForbidden and c:IsForbidden()) and c:IsShown() and c ~= CI.dimTop then
            for _, r in ipairs({ c:GetRegions() }) do regs[#regs + 1] = r end
        end
    end
    local icon, iconA
    local copies = {}
    for _, r in ipairs(regs) do
        if r.GetObjectType and r:GetObjectType() == "Texture" and r:IsShown() then
            local layer, sub = r:GetDrawLayer()
            local w, h = r:GetWidth(), r:GetHeight()
            local a = w * h
            -- 아이콘 후보: 정사각 · 탭보다 작음 · ARTWORK 쪽
            if (layer == "ARTWORK" or layer == "OVERLAY") and math.abs(w - h) < 4 and w < src:GetWidth() - 4 then
                if not iconA or a > iconA then icon, iconA = r, a end
            end
            copies[#copies + 1] = { r = r, layer = layer, sub = sub }
        end
    end
    local list = {}
    local scx, scy = src:GetCenter()
    local sl, sr, st, sb = src:GetLeft(), src:GetRight(), src:GetTop(), src:GetBottom()
    local function inside(r)
        -- 탭 바깥으로 크게 삐져나온 그림(고른 탭의 뾰족 장식 · 그림자)은 빼요
        local l, rr, tp, b = r:GetLeft(), r:GetRight(), r:GetTop(), r:GetBottom()
        if not (l and sl) then return true end
        return l >= sl - 3 and rr <= sr + 3 and tp <= st + 3 and b >= sb - 3
    end
    for _, e in ipairs(copies) do
        local r = e.r
        if r ~= icon and inside(r) then
            local x = t:CreateTexture(nil, e.layer == "ARTWORK" and "BORDER" or e.layer, nil, e.sub)
            local atlas = r.GetAtlas and r:GetAtlas()
            if atlas then x:SetAtlas(atlas) else x:SetTexture(r:GetTexture()); x:SetTexCoord(r:GetTexCoord()) end
            x:SetVertexColor(r:GetVertexColor()); x:SetAlpha(r:GetAlpha())
            if r.GetBlendMode then x:SetBlendMode(r:GetBlendMode()) end
            -- 위치: 탭 가운데 기준 같은 자리 (고른 탭이 조금 커도 맞게)
            local rcx, rcy = r:GetCenter()
            if scx and rcx then
                x:SetSize(r:GetWidth(), r:GetHeight()); x:SetPoint("CENTER", t, "CENTER", rcx - scx, rcy - scy)
            else x:SetAllPoints(t) end
            list[#list + 1] = x
        end
    end
    if asSet then
        for _, x in ipairs(list) do x:Hide() end
        return list
    end
    if #list > 0 then t.edge:Hide(); t.bg:Hide(); t.cloned = true; t.normSet = list end
    if icon then
        local icx, icy = icon:GetCenter()
        t.ic:ClearAllPoints(); t.ic:SetSize(icon:GetWidth(), icon:GetHeight())
        if scx and icx then t.ic:SetPoint("CENTER", t, "CENTER", icx - scx, icy - scy) else t.ic:SetPoint("CENTER") end
        t.ic:SetDrawLayer(icon:GetDrawLayer())
    end
    return list
end
-- 토끼 탭 아이콘 후보 (게임 아이콘 · 오른쪽 클릭으로 돌려 보기) · [3] = 돋보기 겹침
CI.ICONS = {
    { "Interface\\AddOns\\LeelUI\\media\\ci_ilvl", "금 메달 토끼 iL", nil, true },
    { "Interface\\Icons\\Trade_Engraving", "마법부여 막대" },
    { "Interface\\Icons\\INV_Enchant_EssenceMagicLarge", "마법 정수" },
    { "Interface\\Icons\\INV_Enchant_ShardBrilliantLarge", "빛나는 결정" },
    { "Interface\\Icons\\INV_Misc_Spyglass_03", "망원경" },
    { "Interface\\Icons\\Spell_Holy_GreaterBlessingofKings", "왕의 축복" },
    { "Interface\\Icons\\INV_Misc_Book_11", "마법책" },
    { "Interface\\Icons\\INV_Chest_Plate06", "갑옷 + 돋보기", true },
    { "Interface\\Icons\\INV_Helmet_03", "투구" },
    { "Interface\\Icons\\INV_Shield_06", "방패" },
    { "Interface\\Icons\\Trade_BlackSmithing", "대장기술 망치" },
    { "Interface\\Icons\\INV_Misc_ArmorKit_17", "방어구 키트" },
    { "Interface\\Icons\\INV_Jewelry_Talisman_07", "부적" },
    { "Interface\\Icons\\Achievement_Level_60", "60 레벨" },
    { "Interface\\Icons\\INV_Misc_Gem_Variety_01", "보석 여러 개" },
    { "Interface\\Icons\\Spell_Holy_SealOfMight", "힘의 문장" },
    { "Interface\\Icons\\INV_Sword_04", "검" },
}
-- 아이콘 고르기 창: 탭 오른쪽 클릭 → 후보를 진짜 게임 아이콘으로 한눈에 보고 누르면 바꿔요
function CI.Picker(anchor)
    local P = CI.pick
    if not P then
        P = CreateFrame("Frame", "LeelUI_CharIconPick", UIParent)
        P:SetFrameStrata("DIALOG"); P:EnableMouse(true); P:SetClampedToScreen(true)
        P.bg = P:CreateTexture(nil, "BACKGROUND"); P.bg:SetAllPoints(); P.bg:SetColorTexture(0.075, 0.062, 0.048, 0.97)
        P.edge = P:CreateTexture(nil, "BACKGROUND", nil, -1); P.edge:SetPoint("TOPLEFT", -2, 2); P.edge:SetPoint("BOTTOMRIGHT", 2, -2); P.edge:SetColorTexture(0.6, 0.47, 0.25, 1)
        P.h = P:CreateFontString(nil, "OVERLAY"); P.h:SetFont(ns.FONT, 13, ""); P.h:SetTextColor(1, 0.82, 0); P.h:SetPoint("TOPLEFT", 10, -8); P.h:SetText(L("탭 아이콘 고르기"))
        P.x = CI.Btn(P, "x", false, 18); P.x:SetHeight(16); P.x:SetPoint("TOPRIGHT", -6, -6); P.x:SetScript("OnClick", function() P:Hide() end)
        P.btns = {}
        local cols, sz, gap = 4, 52, 8
        for i, e in ipairs(CI.ICONS) do
            local b = CreateFrame("Button", nil, P); b:SetSize(sz, sz + 16)
            b:SetPoint("TOPLEFT", 10 + ((i - 1) % cols) * (sz + gap), -30 - math.floor((i - 1) / cols) * (sz + 22))
            b.sel = b:CreateTexture(nil, "BACKGROUND"); b.sel:SetPoint("TOPLEFT", -3, 3); b.sel:SetSize(sz + 6, sz + 6); b.sel:SetColorTexture(1, 0.82, 0, 1)
            b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetPoint("TOPLEFT", 0, 0); b.ic:SetSize(sz, sz); b.ic:SetTexture(e[1]); b.ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            if e[3] then
                local m = b:CreateTexture(nil, "OVERLAY"); m:SetTexture("Interface\\Common\\UI-Searchbox-Icon"); m:SetVertexColor(1, 0.9, 0.6)
                m:SetSize(sz * 0.42, sz * 0.42); m:SetPoint("BOTTOMRIGHT", b.ic, "BOTTOMRIGHT", 2, -2)
            end
            b.n = b:CreateFontString(nil, "OVERLAY"); b.n:SetFont(ns.FONT, 10, ""); b.n:SetTextColor(0.85, 0.8, 0.7)
            b.n:SetPoint("TOP", b.ic, "BOTTOM", 0, -2); b.n:SetWidth(sz + gap); b.n:SetWordWrap(false); b.n:SetText(i .. ". " .. L(e[2]))
            b:SetScript("OnClick", function() CI.DB().icon = i; CI.SetIcon(); CI.Picker(anchor) end)
            b:SetScript("OnEnter", function(self) self.ic:SetVertexColor(1, 1, 0.8) end)
            b:SetScript("OnLeave", function(self) self.ic:SetVertexColor(1, 1, 1) end)
            P.btns[i] = b
        end
        local rows = math.ceil(#CI.ICONS / cols)
        P:SetSize(20 + cols * (sz + gap) - gap, 38 + rows * (sz + 22))
        CI.pick = P
    end
    for i, b in ipairs(P.btns) do b.sel:SetShown((CI.DB().icon or 1) == i) end
    P:ClearAllPoints(); P:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, 0)
    P:Show()
end
function CI.SetIcon(t)
    t = t or CI.tab
    if not (t and t.ic) then return end
    local d = CI.DB()
    -- 금 메달 토끼(A)로 고정
    if not d.iconA then d.iconA = true; d.icon = 1 end
    local e = CI.ICONS[d.icon or 1] or CI.ICONS[1]
    t.ic:SetTexture(e[1])
    if e[4] then t.ic:SetTexCoord(0, 1, 0, 1) else t.ic:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
    if t.mag then t.mag:SetShown(e[3] and true or false) end
end
-- 캐릭터 창 오른쪽 바깥에 따로 붙는 창 · 오른쪽 세로 탭 맨 아래 토끼 탭으로 열고 닫아요
function CI.BuildPanel()
    if CI.P then return CI.P end
    local cf = _G.CharacterFrame
    if not cf then return nil end
    local P = CreateFrame("Frame", "LeelUI_CharCheck", cf)
    P:SetWidth(250)
    -- 포에버 캐릭터 창 오른쪽 세로 단추(평판 · 화폐 …) 바깥으로
    P:SetPoint("TOPLEFT", cf, "TOPRIGHT", CI.DB().gap or 46, 0); P:SetPoint("BOTTOMLEFT", cf, "BOTTOMRIGHT", CI.DB().gap or 46, 0)
    P:SetFrameStrata(cf:GetFrameStrata()); P:SetFrameLevel(cf:GetFrameLevel() + 5); P:EnableMouse(true)
    P.edge = P:CreateTexture(nil, "BACKGROUND", nil, -1); P.edge:SetPoint("TOPLEFT", -2, 2); P.edge:SetPoint("BOTTOMRIGHT", 2, -2); P.edge:SetColorTexture(0.42, 0.33, 0.19, 1)
    P.bg = P:CreateTexture(nil, "BACKGROUND"); P.bg:SetAllPoints(); P.bg:SetColorTexture(0.075, 0.062, 0.048, 1)
    P.h = ns.Font(P, 13, CI.GOLD); P.h:SetPoint("TOPLEFT", 8, -7); P.h:SetText(L("내 장비"))
    P.x = CI.Btn(P, "x", false, 18); P.x:SetHeight(16); P.x:SetPoint("TOPRIGHT", -5, -5)
    P.x:SetScript("OnClick", function() CI.side = false; CI.DB().open = false; CI.HideSide() end)
    P.role = ns.Font(P, 10.5, CI.DIM); P.role:SetPoint("RIGHT", P.x, "LEFT", -6, 0)
    P.l1 = ns.Font(P, 10.5, CI.DIM); P.l1:SetPoint("TOPLEFT", 8, -28); P.l1:SetText(L("평균 템 레벨"))
    P.score = ns.Font(P, 22, CI.GOLD); P.score:SetPoint("TOPLEFT", 8, -41)
    P.pct = ns.Font(P, 10.5, CI.DIM); P.pct:SetPoint("BOTTOMLEFT", P.score, "BOTTOMRIGHT", 8, 2)
    P:SetScript("OnSizeChanged", function() CI.Later() end)
    P:EnableMouseWheel(true)
    P:SetScript("OnMouseWheel", function(self, dl)
        if dl > 0 then self.scroll = math.max(0, (self.scroll or 0) - 2) elseif self.more then self.scroll = (self.scroll or 0) + 2 end
        CI.PaintPanel()
    end)
    P.rows = {}
    P.none = ns.Font(P, 11, CI.DIM); P.none:SetJustifyH("LEFT")
    P.uh = ns.Font(P, 12, CI.GOLD); P.uh:SetText(L("낮은 칸부터"))
    P.warn = ns.Font(P, 10.5, { 1, 0.44, 0.44 }); P.warn:SetJustifyH("RIGHT")
    P:Hide()
    CI.P = P
    -- 토끼 탭: 캐릭터 창 오른쪽 세로 탭(캐릭터 · 평판 · …) 맨 아래에 하나 더 · 못 찾으면 창 오른쪽 위
    local last = CI.FindTabs(cf)
    local t = CreateFrame("Button", "LeelUI_CharCheckBtn", cf)
    local strata = { BACKGROUND = "LOW", LOW = "MEDIUM", MEDIUM = "HIGH", HIGH = "DIALOG", DIALOG = "FULLSCREEN" }
    if last and (last:GetLeft() or 0) >= (cf:GetRight() or 0) - 24 then
        -- 세로로 쌓인 탭 (포에버)
        t:SetSize(last:GetWidth(), last:GetHeight())
        t:SetFrameStrata(last:GetFrameStrata()); t:SetFrameLevel(last:GetFrameLevel() + 1)
        t:SetPoint("TOP", last, "BOTTOM", 0, -2)
        CI.vtab = true
    elseif last then
        t:SetSize(70, last:GetHeight() > 0 and last:GetHeight() or 30)
        t:SetFrameStrata(last:GetFrameStrata()); t:SetFrameLevel(last:GetFrameLevel() + 1)
        t:SetPoint("LEFT", last, "RIGHT", 2, 0)
    else
        t:SetSize(22, 22)
        t:SetFrameStrata(strata[cf:GetFrameStrata()] or "HIGH")
        t:SetPoint("TOPRIGHT", cf, "TOPRIGHT", -34, -3)
    end
    t.edge = t:CreateTexture(nil, "BACKGROUND"); t.edge:SetAllPoints(); t.edge:SetColorTexture(0.42, 0.33, 0.19, 1)
    t.bg = t:CreateTexture(nil, "BORDER"); t.bg:SetPoint("TOPLEFT", 2, -2); t.bg:SetPoint("BOTTOMRIGHT", -2, 2); t.bg:SetColorTexture(0.1, 0.08, 0.06, 1)
    t.ic = t:CreateTexture(nil, "ARTWORK")
    local isz = math.min(t:GetWidth(), t:GetHeight()) - 10
    t.ic:SetSize(isz, isz); t.ic:SetPoint("CENTER", 0, 0)
    -- 세로 탭이면 옆 탭의 틀 그림(테두리 · 바탕)을 그대로 따라 그려요 · 아이콘만 르엘 것으로
    if CI.vtab and last then pcall(CI.CloneLook, t, last) end
    -- A2 를 블리자드 그림체로: 게임 갑옷 아이콘 + 게임 돋보기 (테두리는 잘라서 다른 탭과 같게)
    t.mag = t:CreateTexture(nil, "OVERLAY", nil, 2); t.mag:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    t.mag:SetVertexColor(1, 0.9, 0.6); t.mag:SetPoint("BOTTOMRIGHT", t.ic, "BOTTOMRIGHT", 2, -2)
    t.mag:SetSize(math.max(12, t.ic:GetWidth() * 0.42), math.max(12, t.ic:GetHeight() * 0.42))
    CI.SetIcon(t)
    t:RegisterForClicks("LeftButtonUp")
    t:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" then
            -- 오른쪽 클릭 = 아이콘 고르기 창 (진짜 게임 아이콘으로 한눈에)
            if CI.pick and CI.pick:IsShown() then CI.pick:Hide() else CI.Picker(self) end
            return
        end
        -- 평판 · 숙련 같은 다른 화면에서 누르면 캐릭터 화면으로 먼저 돌아와서 열어요
        local pd = _G.PaperDollFrame
        if pd and not pd:IsShown() then
            CI.side = true; CI.DB().open = true
            if _G.ToggleCharacter then pcall(_G.ToggleCharacter, "PaperDollFrame") end
            C_Timer.After(0.05, function() if CI.side then CI.ShowSide() end end)
            return
        end
        CI.side = not CI.side; CI.DB().open = CI.side
        if CI.side then CI.ShowSide() else CI.HideSide() end
    end)
    -- 툴팁은 화면 오른쪽 끝이라 왼쪽으로 · 두 줄로 짧게
    t:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(L("내 장비"), 1, 0.82, 0)
        GameTooltip:AddLine(L("평균 템 레벨 · 낮은 칸부터"), 1, 1, 1)
        GameTooltip:AddLine(L("마부 없으면 추천 마부"), 1, 1, 1)
        local _, _, _, miss = CI.ST.Info()
        if #miss > 0 then GameTooltip:AddLine((L("마부 빠짐 %d칸")):format(#miss), 1, 0.38, 0.38) end
        GameTooltip:Show()
    end)
    t:SetScript("OnLeave", function() GameTooltip:Hide() end)
    CI.tab = t
    -- 다른 탭(세로 탭 · 위쪽 작은 탭)을 누르면 르엘 탭은 꺼지고 그 탭이 골라져요
    local function off() if CI.side then CI.side = false; CI.DB().open = false; CI.HideSide() end end
    for _, b in ipairs(CI.tabs or {}) do
        if b ~= t and not b.leelHooked then b:HookScript("OnMouseDown", off); b.leelHooked = true end
    end
    for i = 1, 6 do
        local b = _G["PaperDollSidebarTab" .. i]
        if b and not b.leelHooked then b:HookScript("OnMouseDown", off); b.leelHooked = true end
    end
    -- 맨 위 세로 탭(캐릭터) 은 르엘 탭이 켜져 있는 동안 「안 고름」 처럼 살짝 어둡게
    local top
    for _, b in ipairs(CI.tabs or {}) do
        if b ~= t and (not top or (b:GetTop() or 0) > (top:GetTop() or 0)) then top = b end
    end
    if top then
        CI.topTab = top
        local d = CreateFrame("Frame", nil, top); d:SetAllPoints(top); d:SetFrameLevel(top:GetFrameLevel() + 10)
        d.t = d:CreateTexture(nil, "OVERLAY", nil, 7); d.t:SetAllPoints(); d.t:SetColorTexture(0, 0, 0, 0.55)
        d:Hide()
        CI.dimTop = d
    end
    return P
end
-- 토끼 탭 귀퉁이 숫자 = 마부 빠짐 수
function CI.Badge()
    local t = CI.tab
    if not t then return end
    if not t.badge then
        t.badge = CreateFrame("Frame", nil, t); t.badge:SetSize(16, 16); t.badge:SetPoint("TOPRIGHT", t, "TOPRIGHT", -1, -1)
        t.badge:SetFrameLevel(t:GetFrameLevel() + 5)
        t.badge.bg = t.badge:CreateTexture(nil, "ARTWORK"); t.badge.bg:SetAllPoints()
        t.badge.bg:SetTexture((ns.MEDIA or "Interface\\AddOns\\LeelUI\\media\\") .. "circle"); t.badge.bg:SetVertexColor(0.8, 0.12, 0.12, 1)
        t.badge.t = t.badge:CreateFontString(nil, "OVERLAY"); t.badge.t:SetFont(ns.FONT, 10, "OUTLINE"); t.badge.t:SetPoint("CENTER", 0, 0)
    end
    local _, _, _, miss = CI.ST.Info()
    t.badge.t:SetText(#miss)
    t.badge:SetShown(#miss > 0)
end
function CI.Sel(on)
    local t = CI.tab
    if not t then return end
    if CI.dimTop then CI.dimTop:SetShown(on) end
    if t.cloned then
        -- 고른 모양 = 지금 고른 블리자드 탭(맨 위 캐릭터 탭)의 테두리를 그대로 복사해서 바꿔 끼워요
        if not t.selSet and CI.topTab then
            local ok, list = pcall(CI.CloneLook, t, CI.topTab, true)
            t.selSet = ok and list or {}
        end
        local hasSel = t.selSet and #t.selSet > 0
        for _, x in ipairs(t.selSet or {}) do x:SetShown(on) end
        for _, x in ipairs(t.normSet or {}) do x:SetShown(not (on and hasSel)) end
        -- 복사가 안 되면 금색 네 변으로 대신
        if not hasSel then
            if not t.selE then
                local function edge(p1, p2, w, h)
                    local x = t:CreateTexture(nil, "OVERLAY", nil, 6); x:SetColorTexture(1, 0.82, 0, 1)
                    x:SetPoint(p1, t, p1, 0, 0); x:SetPoint(p2, t, p2, 0, 0)
                    if w then x:SetWidth(w) else x:SetHeight(h) end
                    return x
                end
                t.selE = { edge("TOPLEFT", "TOPRIGHT", nil, 2), edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2), edge("TOPLEFT", "BOTTOMLEFT", 2), edge("TOPRIGHT", "BOTTOMRIGHT", 2) }
            end
            for _, x in ipairs(t.selE) do x:SetShown(on) end
        end
    else
        t.edge:SetColorTexture(on and 1 or 0.42, on and 0.82 or 0.33, on and 0 or 0.19, 1)
    end
end
function CI.HideSide()
    if CI.P then CI.P:Hide() end
    pcall(CI.OV.Hide)
    CI.Sel(false)
end
function CI.ShowSide()
    local P = CI.BuildPanel()
    if not P then return end
    CI.Sel(true)
    -- 능력치 목록 자리에 그대로 (찾으면) · 못 찾으면 예전처럼 옆 창
    local ok, done = pcall(CI.OV.Show)
    if ok and done then P:Hide(); return end
    P:Show()
    CI.PaintPanel()
end
function CI.Row(P, i)
    local r = P.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, P); r:SetHeight(18)
    r.slot = ns.Font(r, 10.5, CI.DIM); r.slot:SetPoint("TOPLEFT", 0, -2); r.slot:SetWidth(32); r.slot:SetJustifyH("LEFT")
    r.lv = ns.Font(r, 11, { 1, 1, 1 }); r.lv:SetPoint("TOPLEFT", 32, -2); r.lv:SetWidth(22); r.lv:SetJustifyH("RIGHT")
    r.n = ns.Font(r, 11, { 1, 1, 1 }); r.n:SetPoint("TOPLEFT", 58, -2); r.n:SetJustifyH("LEFT"); r.n:SetWordWrap(false)
    r.en = ns.Font(r, 10.5, CI.DIM); r.en:SetPoint("TOPRIGHT", 0, -2); r.en:SetJustifyH("RIGHT"); r.en:SetWordWrap(false)
    r.rec = ns.Font(r, 10.5, { 1, 0.83, 0.42 }); r.rec:SetPoint("TOPLEFT", 58, -19); r.rec:SetJustifyH("LEFT"); r.rec:SetWordWrap(false)
    r.cp = CI.Btn(r, L("복사"), false, 30); r.cp:SetHeight(14); r.cp:SetPoint("TOPRIGHT", 0, -18); r.cp.t:SetFont(ns.FONT, 9.5, "")
    r.line = r:CreateTexture(nil, "BACKGROUND"); r.line:SetColorTexture(0.24, 0.19, 0.12, 0.7); r.line:SetHeight(1)
    r.line:SetPoint("TOPLEFT", 0, 0); r.line:SetPoint("TOPRIGHT", 0, 0)
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", self.inv)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.cp:SetScript("OnClick", function(self)
        local p = self:GetParent()
        if p.recText then CI.Copy((L("마부사 구해요 · %s %s")):format(L(CI.KO[p.inv] or ""), p.recText)) end
    end)
    r.cp:HookScript("OnEnter", function(self)
        local p = self:GetParent()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText((L("%s 추천 마부")):format(L(CI.KO[p.inv] or "")), 1, 0.82, 0)
        if p.recText then GameTooltip:AddLine(p.recText, 1, 1, 1) end
        if p.spec then GameTooltip:AddLine((L("%s 기준 · 능력치 가중치로 고른 1순위")):format(L(p.spec)), 0.62, 0.56, 0.48, true) end
        GameTooltip:AddLine(L("누르면 「마부사 구해요 · …」 를 채팅 입력칸에 넣어요 (보내기는 직접)"), 0.62, 0.56, 0.48, true)
        GameTooltip:Show()
    end)
    P.rows[i] = r
    return r
end
-- 낀 칸만 평균 (빈 칸을 0 으로 세지 않아요)
function CI.AvgLevel()
    local sum, n = 0, 0
    for _, inv in pairs(CI.SLOTS) do
        local lv = CI.Level(GetInventoryItemLink("player", inv))
        if lv then sum = sum + lv; n = n + 1 end
    end
    return n > 0 and sum / n or nil
end
function CI.PaintPanel()
    local d = CI.DB()
    local cf = _G.CharacterFrame
    if not cf then return end
    local P = CI.BuildPanel()
    if not P then return end
    CI.tab:SetShown(d.panel and true or false)
    pcall(CI.Badge)
    if not d.panel then CI.side = false end
    if CI.side == nil then CI.side = d.open ~= false end   -- 처음엔 열어 둬요
    if not (CI.side and cf:IsShown()) then CI.HideSide(); return end
    if CI.OV.F and CI.OV.F:IsShown() then CI.OV.Paint(); return end
    if not P:IsShown() then CI.ShowSide(); return end
    local W = math.max(150, P:GetWidth() or 190)
    local tag, t = CI.Spec()
    local spec = tag and CI.TREE[tag] and CI.TREE[tag][t]
    P.role:SetText(spec and L(spec) or "")
    -- 평균 · 가장 낮은 · 높은
    local list = {}
    local lo, hi
    for _, inv in pairs(CI.SLOTS) do
        local link = GetInventoryItemLink("player", inv)
        if link then
            local lv = CI.Level(link) or 0
            list[#list + 1] = { inv = inv, link = link, lv = lv }
            if not lo or lv < lo then lo = lv end
            if not hi or lv > hi then hi = lv end
        end
    end
    local avg = CI.AvgLevel()
    P.score:SetText(avg and (math.floor(avg * 10 + 0.5) / 10) or "-")
    P.pct:SetText(lo and (L("가장 낮은 %d · 높은 %d")):format(lo, hi) or "")
    -- 낮은 칸부터 · 같으면 칸 순서
    table.sort(list, function(a, b) if a.lv ~= b.lv then return a.lv < b.lv end return a.inv < b.inv end)
    local miss = 0
    for _, e in ipairs(list) do
        e.need = CI.NeedEnchant(e.inv, e.link)
        if e.need then miss = miss + 1; e.rec = CI.Rec(e.inv)
        elseif CI.ENCH[e.inv] then e.ench = CI.EnchName(e.inv) or L("마부 있음") end
    end
    P.warn:SetText(miss > 0 and (L("마부 빠짐 %d")):format(miss) or "")
    P.warn:ClearAllPoints(); P.warn:SetPoint("TOPRIGHT", -8, -76)
    P.uh:ClearAllPoints(); P.uh:SetPoint("TOPLEFT", 8, -74)
    -- 줄 (스크롤)
    local top = -94
    local room = (P:GetHeight() or 360) + top - 6
    P.scroll = math.max(0, math.min(P.scroll or 0, #list - 1))
    local y, shown = 0, 0
    local used = 0
    for i, e in ipairs(list) do
        local r = CI.Row(P, i)
        if i <= P.scroll then r:Hide()
        else
            local h = (e.need and e.rec) and 36 or 20
            if used + h > room then r:Hide()
            else
                r.inv = e.inv; r.recText = e.rec; r.spec = spec
                r:ClearAllPoints(); r:SetPoint("TOPLEFT", 8, top - used); r:SetWidth(W - 16); r:SetHeight(h)
                local nm, _, q = CI.II(e.link)
                local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
                r.slot:SetText(L(CI.KO[e.inv] or ""))
                r.lv:SetText(e.lv > 0 and tostring(e.lv) or "")
                if c then r.lv:SetTextColor(c.r, c.g, c.b); r.n:SetTextColor(c.r, c.g, c.b) else r.lv:SetTextColor(1, 1, 1); r.n:SetTextColor(1, 1, 1) end
                r.n:SetText(nm or "")
                if e.need then r.en:SetText(L("마부 없음")); r.en:SetTextColor(1, 0.38, 0.38)
                elseif e.ench then r.en:SetText(e.ench); r.en:SetTextColor(0.35, 0.82, 0.48)
                else r.en:SetText("-"); r.en:SetTextColor(unpack(CI.DIM)) end
                local ew = math.min(r.en:GetStringWidth() or 40, (W - 16) * 0.45)
                r.en:SetWidth(ew + 2)
                r.n:SetPoint("RIGHT", r, "RIGHT", -(ew + 8), 0)
                if e.need and e.rec then
                    r.rec:SetText((L("추천 · %s")):format(e.rec)); r.rec:Show(); r.cp:Show()
                    r.rec:SetPoint("RIGHT", r, "RIGHT", -36, 0)
                else r.rec:Hide(); r.cp:Hide() end
                r:Show()
                used = used + h
                shown = shown + 1
            end
        end
    end
    for i = #list + 1, #P.rows do P.rows[i]:Hide() end
    P.more = (P.scroll + shown) < #list
    P.none:ClearAllPoints(); P.none:SetPoint("BOTTOMRIGHT", -8, 4); P.none:SetWidth(0)
    if P.more or P.scroll > 0 then P.none:SetText(L("휠로 더 보기")); P.none:Show() else P.none:Hide() end
end

----------------------------------------------------------------------
-- K1: 능력치 목록 맨 위에 「장비」 칸 (평균 템 레벨 · 가장 낮은 칸 · 마부 빠짐)
--   포에버 능력치 칸 구조를 모르니 「일반」 머리 글씨를 찾아서 그 위에 끼워 넣어요
--   머리 · 줄 모양은 「일반」 머리와 「생명력」 줄을 그대로 따라 그려요
----------------------------------------------------------------------
CI.ST = {}
function CI.ST.FindText(root, want, depth)
    depth = depth or 0
    if not root or depth > 9 then return nil end
    for _, r in ipairs({ root:GetRegions() }) do
        if r.GetObjectType and r:GetObjectType() == "FontString" then
            local ok, tx = pcall(r.GetText, r)
            if ok and type(tx) == "string" and not (issecretvalue and issecretvalue(tx)) and want(tx) then return r end
        end
    end
    for _, c in ipairs({ root:GetChildren() }) do
        if not (c.IsForbidden and c:IsForbidden()) then
            local f = CI.ST.FindText(c, want, depth + 1)
            if f then return f end
        end
    end
end
function CI.ST.CloneTex(dst, src, skip)
    local n = 0
    for _, r in ipairs({ src:GetRegions() }) do
        if r ~= skip and r.GetObjectType and r:GetObjectType() == "Texture" and r:IsShown() then
            local layer, sub = r:GetDrawLayer()
            local x = dst:CreateTexture(nil, layer, nil, sub)
            local atlas = r.GetAtlas and r:GetAtlas()
            if atlas then x:SetAtlas(atlas) else x:SetTexture(r:GetTexture()); x:SetTexCoord(r:GetTexCoord()) end
            x:SetVertexColor(r:GetVertexColor()); x:SetAlpha(r:GetAlpha())
            local sl, st, sw = src:GetLeft(), src:GetTop(), src:GetWidth()
            local rl, rt = r:GetLeft(), r:GetTop()
            if sl and rl then
                -- 가로는 줄 폭에 맞춰 늘어나게 (왼쪽 · 오른쪽 여백 그대로)
                local lpad = rl - sl
                local rpad = (sl + sw) - (rl + r:GetWidth())
                x:SetPoint("TOPLEFT", dst, "TOPLEFT", lpad, rt - st)
                x:SetPoint("TOPRIGHT", dst, "TOPRIGHT", -rpad, rt - st)
                x:SetHeight(r:GetHeight())
            else x:SetAllPoints(dst) end
            n = n + 1
        end
    end
    return n
end
-- 「일반」 머리 · 「생명력」 줄 찾기 (모양을 따라 그리려고)
function CI.ST.Find()
    if CI.ST.head and CI.ST.head:GetParent() then return true end
    local cf = _G.CharacterFrame
    if not cf then return false end
    local gen = CI.ST.FindText(cf, function(t) return t == "일반" or t == "General" or t == (_G.GENERAL or "") end)
    local hp = CI.ST.FindText(cf, function(t) return t:find("^" .. (_G.HEALTH or "생명력")) ~= nil end)
    CI.ST.dbg = (gen and ("일반=" .. tostring(gen:GetParent():GetName() or gen:GetParent():GetObjectType())) or "일반 못 찾음") .. " · " .. (hp and ("생명력=" .. tostring(hp:GetParent():GetName() or hp:GetParent():GetObjectType())) or "생명력 못 찾음")
    if not (gen and hp) then return false end
    CI.ST.gen, CI.ST.hp = gen, hp
    CI.ST.head, CI.ST.row = gen:GetParent(), hp:GetParent()
    for _, r in ipairs({ CI.ST.row:GetRegions() }) do
        if r.GetObjectType and r:GetObjectType() == "FontString" and r ~= hp then CI.ST.val = r; break end
    end
    return true
end
function CI.ST.Info()
    local lo, loInv
    local miss = {}
    for _, inv in pairs(CI.SLOTS) do
        local link = GetInventoryItemLink("player", inv)
        if link then
            local lv = CI.Level(link)
            if lv and (not lo or lv < lo) then lo, loInv = lv, inv end
            if CI.NeedEnchant(inv, link) then miss[#miss + 1] = inv end
        end
    end
    table.sort(miss)
    return CI.AvgLevel(), lo, loInv, miss
end
function CI.ST.CopyAll()
    local _, _, _, miss = CI.ST.Info()
    if #miss == 0 then return end
    local parts = {}
    for _, inv in ipairs(miss) do
        local rec = CI.Rec(inv)
        parts[#parts + 1] = L(CI.KO[inv] or "") .. (rec and (" " .. rec) or "")
    end
    CI.Copy((L("마부사 구해요 · %s")):format(table.concat(parts, ", ")))
end

----------------------------------------------------------------------
-- 토끼 탭을 누르면: 능력치 목록 자리에 「장비」 목록을 같은 모양으로 (머리 · 줄 그림을 따라 그려요)
----------------------------------------------------------------------
CI.OV = {}
function CI.OV.Build()
    if CI.OV.F then return CI.OV.F end
    if not CI.ST.Find() then return nil end
    -- 「일반」 머리와 「생명력」 줄을 둘 다 품은 가장 가까운 틀 = 목록 전체 · 그 바깥 틀 = 보이는 자리
    local anc = {}
    local p = CI.ST.head:GetParent()
    while p do anc[p] = true; p = p:GetParent() end
    local content = CI.ST.row:GetParent()
    while content and not anc[content] do content = content:GetParent() end
    content = content or CI.ST.head:GetParent()
    local host = content:GetParent() or content
    local cf = _G.CharacterFrame
    local F = CreateFrame("Frame", "LeelUI_CharGearList", host)
    if host == cf or host == _G.PaperDollFrame or host == UIParent then F:SetAllPoints(content) else F:SetAllPoints(host) end
    F:SetFrameLevel(content:GetFrameLevel() + 20); F:EnableMouse(true); F:EnableMouseWheel(true)
    F:SetScript("OnMouseWheel", function(self, dl)
        if dl > 0 then self.off = math.max(0, (self.off or 0) - 2) elseif self.more then self.off = (self.off or 0) + 2 end
        CI.OV.Paint()
    end)
    F.content = content
    CI.ST.dbg = (CI.ST.dbg or "") .. " · 목록=" .. tostring(content:GetName() or content:GetObjectType()) .. " · 자리=" .. tostring(host:GetName() or host:GetObjectType())
    F.heads, F.rows = {}, {}
    local head, row = CI.ST.head, CI.ST.row
    F.hh = head:GetHeight() > 0 and head:GetHeight() or 26
    F.rh = row:GetHeight() > 0 and row:GetHeight() or 18
    F.lw = head:GetWidth() > 0 and head:GetWidth() or nil
    -- 머리 아래 첫 줄까지 · 줄 사이 간격 (원래 목록에서 재요)
    local hb, rt = head:GetBottom(), row:GetTop()
    F.gapHR = (hb and rt and hb - rt >= 0 and hb - rt < 20) and (hb - rt) or 2
    -- 가로 여백 (원래 머리 · 줄과 같게)
    local cl = content:GetLeft()
    F.hx = (cl and head:GetLeft()) and (head:GetLeft() - cl) or 4
    F.rx = (cl and row:GetLeft()) and (row:GetLeft() - cl) or 4
    F:Hide()
    CI.OV.F = F
    return F
end
function CI.OV.Head(i)
    local F = CI.OV.F
    local h = F.heads[i]
    if h then return h end
    local src, gen = CI.ST.head, CI.ST.gen
    h = CreateFrame("Frame", nil, F); h:SetHeight(F.hh)
    if CI.ST.CloneTex(h, src) == 0 then local t = h:CreateTexture(nil, "BACKGROUND"); t:SetAllPoints(); t:SetColorTexture(0.3, 0.23, 0.15, 1) end
    h.t = h:CreateFontString(nil, "OVERLAY")
    local a, b, c = gen:GetFont(); if a then h.t:SetFont(a, b, c) else h.t:SetFontObject(GameFontNormal) end
    h.t:SetTextColor(gen:GetTextColor()); h.t:SetShadowOffset(gen:GetShadowOffset()); h.t:SetShadowColor(gen:GetShadowColor())
    h.t:SetPoint("CENTER", 0, 0)
    h:EnableMouse(true)
    h:SetScript("OnMouseUp", function(self) if self.click then self.click() end end)
    h:SetScript("OnEnter", function(self)
        if not self.click then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(L("빠진 마부 전부 복사"), 1, 0.82, 0)
        GameTooltip:AddLine(L("누르면 「마부사 구해요 · …」 를 채팅 입력칸에 넣어요 (보내기는 직접)"), 1, 1, 1, true); GameTooltip:Show()
    end)
    h:SetScript("OnLeave", function() GameTooltip:Hide() end)
    F.heads[i] = h
    return h
end
function CI.OV.Row(i)
    local F = CI.OV.F
    local r = F.rows[i]
    if r then return r end
    local src, lab, val = CI.ST.row, CI.ST.hp, CI.ST.val
    r = CreateFrame("Button", nil, F); r:SetHeight(F.rh)
    CI.ST.CloneTex(r, src)
    r.z = r:CreateTexture(nil, "BACKGROUND", nil, -8); r.z:SetAllPoints(); r.z:SetColorTexture(1, 1, 1, 0.035)
    r.l = r:CreateFontString(nil, "OVERLAY"); r.v = r:CreateFontString(nil, "OVERLAY")
    local a, b, c = lab:GetFont(); r.l:SetFont(a, b, c); r.lc = { lab:GetTextColor() }
    r.l:SetShadowOffset(lab:GetShadowOffset())
    local lx = 8
    local sl = src:GetLeft()
    if sl and lab:GetLeft() then lx = lab:GetLeft() - sl end
    r.lx = lx
    r.l:SetPoint("LEFT", r, "LEFT", lx, 0); r.l:SetJustifyH("LEFT"); r.l:SetWordWrap(false)
    -- 칸 아이콘 (템 그림 · 작은 네모) · 마부 점 (빨강 = 없음 · 초록 = 있음)
    local isz = math.max(12, F.rh - 4)
    r.ic = r:CreateTexture(nil, "ARTWORK"); r.ic:SetSize(isz, isz); r.ic:SetPoint("LEFT", r, "LEFT", lx, 0); r.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.icb = r:CreateTexture(nil, "BORDER"); r.icb:SetPoint("TOPLEFT", r.ic, -1, 1); r.icb:SetPoint("BOTTOMRIGHT", r.ic, 1, -1); r.icb:SetColorTexture(0, 0, 0, 0.8)
    r.dash = r:CreateFontString(nil, "OVERLAY"); r.dash:SetFont(a, b, c); r.dash:SetTextColor(0.42, 0.37, 0.31); r.dash:SetText("-")
    r.dot = r:CreateTexture(nil, "OVERLAY"); r.dot:SetSize(7, 7)
    r.dot:SetTexture((ns.MEDIA or "Interface\\AddOns\\LeelUI\\media\\") .. "circle")
    if val then
        local a2, b2, c2 = val:GetFont(); r.v:SetFont(a2, b2, c2); r.vc = { val:GetTextColor() }
        r.v:SetShadowOffset(val:GetShadowOffset())
        local rx = -8
        if sl and val:GetRight() then rx = val:GetRight() - (sl + src:GetWidth()) end
        r.v:SetPoint("RIGHT", r, "RIGHT", rx, 0); r.rx = rx
    else r.v:SetFont(a, b, c); r.vc = { 1, 1, 1 }; r.v:SetPoint("RIGHT", -8, 0); r.rx = -8 end
    r.v:SetJustifyH("RIGHT"); r.v:SetWordWrap(false)
    r.l:SetPoint("RIGHT", r.v, "LEFT", -6, 0)
    r:SetScript("OnEnter", function(self) if self.tip then self.tip(self) end end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self) if self.click then self.click(self) end end)
    F.rows[i] = r
    return r
end
-- 보여 줄 줄 목록 만들기
function CI.OV.Lines()
    local out = {}
    local avg, lo, loInv, miss = CI.ST.Info()
    local tag, tr = CI.Spec()
    local spec = tag and CI.TREE[tag] and CI.TREE[tag][tr]
    -- L1: 맨 위 큰 숫자 (블리자드 「아이템 레벨」 처럼)
    out[#out + 1] = { head = L("아이템 레벨") }
    local t = {}
    local qsum, qn = 0, 0
    for _, inv in pairs(CI.SLOTS) do
        local link = GetInventoryItemLink("player", inv)
        if link then
            local lv = CI.Level(link) or 0
            local _, _, q, _, _, _, _, _, _, tex = CI.II(link)
            t[#t + 1] = { inv = inv, link = link, lv = lv, q = q, tex = tex }
            if q then qsum = qsum + q; qn = qn + 1 end
        end
    end
    local hiLv
    for _, e in ipairs(t) do if not hiLv or e.lv > hiLv then hiLv = e.lv end end
    local aq = qn > 0 and math.floor(qsum / qn + 0.5) or 1
    out[#out + 1] = { big = avg and tostring(math.floor(avg * 10 + 0.5) / 10) or "-", q = aq,
        sub = lo and (L("가장 낮은 %d · 가장 높은 %d")):format(lo, hiLv or lo) or "",
        tip = function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(L("평균 템 레벨"), 1, 0.82, 0); GameTooltip:AddLine(L("낀 칸만 평균 내요 (빈 칸은 빼요)"), 1, 1, 1, true); GameTooltip:Show() end }
    -- 부위: 템 레벨만 · 마부는 작은 점
    out[#out + 1] = { head = L("부위"), click = #miss > 0 and function() CI.ST.CopyAll() end or nil }
    out[#out + 1] = { cols = true }   -- H1: 장비 · iL · 마부
    table.sort(t, function(a, b) if a.lv ~= b.lv then return a.lv < b.lv end return a.inv < b.inv end)
    local avgN = avg or 0
    for _, e in ipairs(t) do
        local inv = e.inv
        local c = e.q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.q]
        local vc = c and { c.r, c.g, c.b } or { 1, 1, 1 }
        if avgN > 0 and e.lv > 0 and e.lv <= avgN - 5 then vc = { 1, 0.6, 0.25 } end
        local need = CI.NeedEnchant(inv, e.link)
        local dot
        if need then dot = "no" elseif CI.ENCH[inv] then dot = "ok" end
        local rec, key, best
        if need then rec, key, best = CI.Rec(inv) end
        local cur = (not need and CI.ENCH[inv]) and CI.EnchName(inv) or nil
        local click = rec and function() CI.Copy((L("마부사 구해요 · %s %s")):format(L(CI.KO[inv] or ""), rec)) end or nil
        local tip = function(self)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT"); pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", inv)
            if need then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(L("마부 없음"), 1, 0.38, 0.38)
                if rec then
                    GameTooltip:AddLine((L("추천 · %s")):format(rec), 1, 0.83, 0.42)
                    if best then GameTooltip:AddLine((L("1순위 %s 는 아직 구할 곳이 없어서 지금 구할 수 있는 것으로")):format(best), 0.62, 0.56, 0.48, true) end
                    if spec then GameTooltip:AddLine((L("%s 기준 · 능력치 가중치로 고른 1순위")):format(L(spec)), 0.62, 0.56, 0.48, true) end
                    GameTooltip:AddLine(L("누르면 「마부사 구해요 · …」 를 채팅 입력칸에 넣어요 (보내기는 직접)"), 0.62, 0.56, 0.48, true)
                end
            end
            GameTooltip:Show()
        end
        out[#out + 1] = { l = L(CI.KO[inv] or ""), v = tostring(e.lv), vc = vc, tex = e.tex, dot = dot, slot = true, tip = tip, click = click }
    end
    return out
end
function CI.OV.Paint()
    local F = CI.OV.F
    if not (F and F:IsShown()) then return end
    local lines = CI.OV.Lines()
    -- 보이는 높이: 우리 틀이 실제 보이는 칸(잘리는 틀)보다 길 수 있어서, 잘리는 틀 아래 끝까지만
    local H = F:GetHeight() or 300
    local top = F:GetTop()
    local p = F:GetParent()
    while p and top do
        local clips = (p.DoesClipChildren and p:DoesClipChildren()) or p:GetObjectType() == "ScrollFrame"
        if clips and p:GetBottom() and p:GetTop() then
            H = math.min(H, top - p:GetBottom())
        end
        p = p:GetParent()
    end
    local cf = _G.CharacterFrame
    if cf and cf:GetBottom() and top then H = math.min(H, top - cf:GetBottom() - 8) end
    H = H - 4
    F.off = math.max(0, math.min(F.off or 0, #lines - 1))
    local y, hi, ri, stripe = -2, 0, 0, 0
    local shown = 0
    for i = F.off + 1, #lines do
        local e = lines[i]
        local need = e.head and (F.hh + F.gapHR + 2) or (e.big and 48) or (e.cols and 17) or F.rh
        if -y + need > H then break end
        if e.cols then
            if not F.cols then
                local C = CreateFrame("Frame", nil, F); C:SetHeight(16)
                local a, b, c = CI.ST.hp:GetFont()
                local function fs(t) local x = C:CreateFontString(nil, "OVERLAY"); x:SetFont(a, math.max(9, (b or 12) - 2), c); x:SetTextColor(0.78, 0.7, 0.54); x:SetText(L(t)); return x end
                C.a, C.b, C.c = fs("장비"), fs("iL"), fs("마부")
                C.line = C:CreateTexture(nil, "ARTWORK"); C.line:SetHeight(1); C.line:SetColorTexture(0.42, 0.33, 0.19, 0.9)
                C.line:SetPoint("BOTTOMLEFT", 0, 0); C.line:SetPoint("BOTTOMRIGHT", 0, 0)
                F.cols = C
            end
            local C = F.cols
            local r1 = CI.OV.Row(1)   -- 줄 글씨 자리와 똑같이 맞추려고
            local rx, lx = r1.rx or -8, r1.lx or 8
            local dc = rx - 10
            C:ClearAllPoints(); C:SetPoint("TOPLEFT", F, "TOPLEFT", F.rx, y); C:SetWidth(F.lw and (F.lw - (F.rx - F.hx) * 2) or (F:GetWidth() - F.rx * 2))
            C.a:ClearAllPoints(); C.a:SetPoint("LEFT", C, "LEFT", lx, 1)
            C.c:ClearAllPoints(); C.c:SetPoint("CENTER", C, "RIGHT", dc, 1)
            C.b:ClearAllPoints(); C.b:SetPoint("RIGHT", C, "RIGHT", dc - 14, 1)
            C:Show(); F.colsShown = true
            y = y - 17
        elseif e.big then
            if not F.big then
                local B = CreateFrame("Frame", nil, F); B:SetHeight(46); B:EnableMouse(true)
                B.n = B:CreateFontString(nil, "OVERLAY"); B.n:SetFont(ns.FONT, 26, "OUTLINE"); B.n:SetPoint("TOP", 0, -2)
                B.s = B:CreateFontString(nil, "OVERLAY"); B.s:SetFont(ns.FONT, 10.5, ""); B.s:SetPoint("TOP", B.n, "BOTTOM", 0, -2); B.s:SetTextColor(0.62, 0.56, 0.48)
                B:SetScript("OnLeave", function() GameTooltip:Hide() end)
                F.big = B
            end
            local B = F.big
            B:ClearAllPoints(); B:SetPoint("TOPLEFT", F, "TOPLEFT", F.hx, y); B:SetPoint("TOPRIGHT", F, "TOPRIGHT", -F.hx, y)
            local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.q or 1]
            B.n:SetText(e.big); if c then B.n:SetTextColor(c.r, c.g, c.b) else B.n:SetTextColor(1, 1, 1) end
            B.s:SetText(e.sub or "")
            B:SetScript("OnEnter", e.tip)
            B:Show(); F.bigShown = true
            y = y - 48
        elseif e.head then
            if hi > 0 or ri > 0 then y = y - 4 end
            hi = hi + 1
            local h = CI.OV.Head(hi)
            h:ClearAllPoints(); h:SetPoint("TOPLEFT", F, "TOPLEFT", F.hx, y)
            if F.lw then h:SetWidth(F.lw) else h:SetPoint("RIGHT", F, "RIGHT", -F.hx, 0) end
            h.t:SetText(e.head); h.click = e.click; h:Show()
            y = y - F.hh - F.gapHR
            stripe = 0
        else
            ri = ri + 1
            stripe = stripe + 1
            local r = CI.OV.Row(ri)
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", F, "TOPLEFT", F.rx, y)
            r:SetWidth(F.lw and (F.lw - (F.rx - F.hx) * 2) or (F:GetWidth() - F.rx * 2))
            r.l:SetText(e.l or ""); r.l:SetTextColor(unpack(r.lc))
            -- 아이콘 있으면 글씨를 그만큼 오른쪽으로
            r.l:ClearAllPoints()
            if e.tex then r.ic:SetTexture(e.tex); r.ic:Show(); r.icb:Show(); r.l:SetPoint("LEFT", r.ic, "RIGHT", 5, 0)
            else r.ic:Hide(); r.icb:Hide(); r.l:SetPoint("LEFT", r, "LEFT", r.lx or 8, 0) end
            r.l:SetPoint("RIGHT", r.v, "LEFT", -6, 0)
            r.v:ClearAllPoints()
            -- 마부 칸: 줄 오른쪽 끝에서 고정 폭 (머리 「마부」 글씨와 가운데 맞춤)
            local dc = (r.rx or -8) - 10
            r.dot:Hide(); r.dash:Hide()
            if e.dot then
                r.dot:Show(); r.dot:ClearAllPoints(); r.dot:SetPoint("CENTER", r, "RIGHT", dc, 0)
                if e.dot == "no" then r.dot:SetVertexColor(0.88, 0.25, 0.25) else r.dot:SetVertexColor(0.35, 0.82, 0.48) end
            elseif e.slot then
                r.dash:Show(); r.dash:ClearAllPoints(); r.dash:SetPoint("CENTER", r, "RIGHT", dc, 0)
            end
            r.v:SetPoint("RIGHT", r, "RIGHT", dc - 14, 0)
            F.dc = dc
            r.v:SetText(e.v or ""); r.v:SetTextColor(unpack(e.vc or r.vc))
            -- 왼쪽 글씨는 다 보이게 먼저 · 오른쪽은 남는 폭만큼 (넘치면 「…」)
            local rw = r:GetWidth() or 200
            local lw = (r.l.GetUnboundedStringWidth and r.l:GetUnboundedStringWidth()) or r.l:GetStringWidth() or 60
            local vw = (r.v.GetUnboundedStringWidth and r.v:GetUnboundedStringWidth()) or r.v:GetStringWidth() or 40
            r.v:SetWidth(math.max(20, math.min(vw + 2, rw - lw - 26)))
            r.z:SetShown(stripe % 2 == 0)
            r.tip, r.click = e.tip, e.click
            r:Show()
            y = y - F.rh
        end
        shown = shown + 1
    end
    if F.cols and not F.colsShown then F.cols:Hide() end
    F.colsShown = nil
    if F.big and not F.bigShown then F.big:Hide() end
    F.bigShown = nil
    for i = hi + 1, #F.heads do F.heads[i]:Hide() end
    for i = ri + 1, #F.rows do F.rows[i]:Hide() end
    F.more = F.off + shown < #lines
end
function CI.OV.Show()
    local F = CI.OV.Build()
    if not F then return false end
    F.content:SetAlpha(0)
    if not F:IsShown() then F.off = 0 end   -- 새로 열면 맨 위부터
    F:Show()
    CI.OV.Paint()
    return true
end
function CI.OV.Hide()
    local F = CI.OV.F
    if not F then return end
    F:Hide()
    F.content:SetAlpha(1)
end


----------------------------------------------------------------------
-- 이벤트
----------------------------------------------------------------------
CI.ev = CreateFrame("Frame")
CI.ev:RegisterEvent("PLAYER_LOGIN")
CI.ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
CI.ev:RegisterEvent("UPDATE_INVENTORY_DURABILITY")
CI.ev:RegisterEvent("ADDON_LOADED")
CI.ev:RegisterEvent("INSPECT_READY")
CI.ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
function CI.Later()
    if CI.pend then return end
    CI.pend = true
    C_Timer.After(0.3, function()
        CI.pend = nil
        if InCombatLockdown and InCombatLockdown() then return end
        CI.PaintChar(); CI.PaintInspect()
    end)
end
CI.ev:SetScript("OnEvent", function(_, e, a)
    if e == "PLAYER_LOGIN" then
        local cf = _G.CharacterFrame
        if cf then
            cf:HookScript("OnShow", function() if CI.OV.F then CI.OV.F.off = 0 end CI.Later() end)
            cf:HookScript("OnHide", function() if CI.P then CI.P:Hide() end if CI.pick then CI.pick:Hide() end end)
        end
        if _G.PaperDollFrame then
            _G.PaperDollFrame:HookScript("OnShow", CI.Later)
            _G.PaperDollFrame:HookScript("OnHide", function() if CI.P then CI.P:Hide() end end)
        end
        if GameTooltip.SetInventoryItem then
            hooksecurefunc(GameTooltip, "SetInventoryItem", function(tt, unit, inv) pcall(CI.Tip, tt, unit, inv) end)
        end
        return
    end
    if e == "ADDON_LOADED" then
        if a == "Blizzard_InspectUI" and _G.InspectFrame and not CI.insp then
            CI.insp = true
            _G.InspectFrame:HookScript("OnShow", CI.Later)
        end
        return
    end
    if e == "GET_ITEM_INFO_RECEIVED" then
        if CI.P and CI.P:IsShown() then CI.Later() end
        return
    end
    if e == "PLAYER_EQUIPMENT_CHANGED" and ns._bn then ns._bn.ci = nil end
    CI.Later()
end)

-- /르엘장비 : 캐릭터 창 열고 「내 장비」 같이
SLASH_LEELUICHARITEM1 = "/르엘장비"
SLASH_LEELUICHARITEM2 = "/leelgear"
SlashCmdList.LEELUICHARITEM = function(msg)
    if msg and (msg:find("탭") or msg:find("칸")) then
        print("|cffff9fb8LeelUI|r 캐릭터 창 세로 탭: " .. tostring(CI.tabFound or "못 찾음") .. " · 능력치: " .. tostring(CI.ST.dbg or "아직"))
        return
    end
    CI.side = true; CI.DB().open = true; CI.DB().panel = true
    local cf = _G.CharacterFrame
    if cf and not cf:IsShown() then
        if _G.ToggleCharacter then pcall(_G.ToggleCharacter, "PaperDollFrame") else cf:Show() end
    end
    C_Timer.After(0.1, CI.ShowSide)
end

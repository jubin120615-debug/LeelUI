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
    if d.panel == nil then d.panel = true end
    return d
end

-- 칸 이름 → 번호
CI.SLOTS = {
    Head = 1, Neck = 2, Shoulder = 3, Back = 15, Chest = 5, Wrist = 9, Hands = 10, Waist = 6, Legs = 7, Feet = 8,
    Finger0 = 11, Finger1 = 12, Trinket0 = 13, Trinket1 = 14, MainHand = 16, SecondaryHand = 17, Ranged = 18,
}
-- 마부할 수 있는 칸 (클래식 기준 · 머리 · 다리 · 어깨는 평판 템이라 빼요)
CI.ENCH = { [15] = true, [5] = true, [9] = true, [10] = true, [8] = true, [16] = true, [17] = true }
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
    if inv == 17 then
        local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
        local ok, _, _, _, loc = pcall(instant, link)
        if not ok or not (loc == "INVTYPE_SHIELD" or loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONOFFHAND") then return false end
    end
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
-- 캐릭터 창 오른쪽 칸(능력치 · 칭호 · 장비 관리)에 네 번째 탭으로 들어가요
CI.PANES = { "CharacterStatsPane", "PaperDollTitlesPane", "PaperDollEquipmentManagerPane" }
function CI.Pane() return _G.CharacterStatsPane end
function CI.BuildPanel()
    if CI.P then return CI.P end
    local pane = CI.Pane()
    local tabs = _G.PaperDollSidebarTabs
    local last = _G.PaperDollSidebarTab3 or _G.PaperDollSidebarTab2
    if not (pane and tabs and last) then return nil end
    local P = CreateFrame("Frame", "LeelUI_CharCheck", pane:GetParent())
    -- 능력치 칸의 스크롤 막대(오른쪽)까지 덮어요 · 뒤 글씨가 비치지 않게 불투명
    P:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0); P:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 12, 0)
    P:SetFrameLevel(pane:GetFrameLevel() + 50); P:EnableMouse(true)
    P.bg = P:CreateTexture(nil, "BACKGROUND"); P.bg:SetAllPoints(); P.bg:SetColorTexture(0.075, 0.062, 0.048, 1)
    P.h = ns.Font(P, 13, CI.GOLD); P.h:SetPoint("TOPLEFT", 8, -6); P.h:SetText(L("내 장비 점검"))
    P.role = ns.Font(P, 10.5, CI.DIM); P.role:SetPoint("TOPRIGHT", -8, -8)
    P.l1 = ns.Font(P, 10.5, CI.DIM); P.l1:SetPoint("TOPLEFT", 8, -28); P.l1:SetText(L("르엘 점수"))
    P.score = ns.Font(P, 20, CI.GOLD); P.score:SetPoint("TOPLEFT", 8, -41)
    P.pct = ns.Font(P, 10.5, CI.DIM); P.pct:SetPoint("BOTTOMLEFT", P.score, "BOTTOMRIGHT", 8, 2)
    P:SetScript("OnSizeChanged", function() CI.Later() end)
    P.rows = {}
    P.none = ns.Font(P, 11, CI.DIM); P.none:SetJustifyH("LEFT")
    P.uh = ns.Font(P, 12, CI.GOLD); P.uh:SetText(L("다음 업그레이드"))
    P.warn = ns.Font(P, 11, { 1, 0.44, 0.44 }); P.warn:SetJustifyH("LEFT")
    P.hitL = ns.Font(P, 10.5, CI.DIM)
    P:Hide()
    CI.P = P
    -- 네 번째 탭 단추 (르엘 토끼)
    local t = CreateFrame("Button", "LeelUI_CharCheckTab", tabs)
    t:SetSize(last:GetWidth() > 0 and last:GetWidth() or 33, last:GetHeight() > 0 and last:GetHeight() or 35)
    t:SetPoint("LEFT", last, "RIGHT", 4, 0)
    t.edge = t:CreateTexture(nil, "BACKGROUND"); t.edge:SetAllPoints(); t.edge:SetColorTexture(0.42, 0.33, 0.19, 1)
    t.ic = t:CreateTexture(nil, "ARTWORK"); t.ic:SetPoint("TOPLEFT", 2, -2); t.ic:SetPoint("BOTTOMRIGHT", -2, 2)
    t.ic:SetTexture((ns.MEDIA or "Interface\\AddOns\\LeelUI\\media\\") .. "icon")
    t.dim = t:CreateTexture(nil, "OVERLAY"); t.dim:SetAllPoints(t.ic); t.dim:SetColorTexture(0, 0, 0, 0.45)
    t:SetScript("OnClick", function() CI.side = true; CI.ShowSide() end)
    t:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(L("내 장비 점검")); GameTooltip:AddLine(L("르엘 점수 · 적중 · 마부 · 수리 · 다음 업그레이드"), 1, 1, 1, true); GameTooltip:Show() end)
    t:SetScript("OnLeave", function() GameTooltip:Hide() end)
    CI.tab = t
    -- 블리자드 탭을 누르면 우리 칸은 닫아요 (누르는 순간 먼저 · 그 다음 블리자드가 칸을 열어요)
    for i = 1, 3 do
        local b = _G["PaperDollSidebarTab" .. i]
        if b then b:HookScript("OnMouseDown", function() CI.side = false; CI.HideSide() end) end
    end
    -- 포에버 능력치 칸이 다시 켜지면 (창 다시 열기 등) 우리 탭일 땐 다시 숨겨요
    for _, n in ipairs(CI.PANES) do
        local f = _G[n]
        if f then f:HookScript("OnShow", function(self) if CI.side and CI.P and CI.P:IsShown() then self:Hide() end end) end
    end
    if _G.PaperDollFrame_SetSidebar then
        hooksecurefunc("PaperDollFrame_SetSidebar", function()
            if CI.showing then return end
            CI.side = false; CI.HideSide()
        end)
    end
    return P
end
function CI.HideSide()
    if CI.P then CI.P:Hide() end
    if CI.tab then CI.tab.edge:SetColorTexture(0.42, 0.33, 0.19, 1); CI.tab.dim:Show() end
end
function CI.ShowSide()
    local P = CI.BuildPanel()
    if not P then return end
    CI.showing = true
    for _, n in ipairs(CI.PANES) do local f = _G[n]; if f then f:Hide() end end
    -- 블리자드 탭 셋은 "안 고름" 모양으로
    for i = 1, 3 do
        local b = _G["PaperDollSidebarTab" .. i]
        if b and b.Hider then b.Hider:Show() end
        if b and b.Highlight then b.Highlight:Hide() end
    end
    CI.showing = nil
    CI.tab.edge:SetColorTexture(1, 0.82, 0, 1); CI.tab.dim:Hide()
    P:Show()
    CI.PaintPanel()
end
function CI.Row(P, i)
    local r = P.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, P); r:SetHeight(40)
    r.ic = r:CreateTexture(nil, "ARTWORK"); r.ic:SetSize(22, 22); r.ic:SetPoint("TOPLEFT", 0, -2)
    r.n = ns.Font(r, 11, { 1, 1, 1 }); r.n:SetPoint("TOPLEFT", r.ic, "TOPRIGHT", 5, 0); r.n:SetPoint("RIGHT", r, "RIGHT", -2, 0)
    r.n:SetJustifyH("LEFT"); r.n:SetWordWrap(false)
    r.g = ns.Font(r, 10.5, { 0.35, 0.82, 0.48 }); r.g:SetPoint("TOPLEFT", r.n, "BOTTOMLEFT", 0, -3)
    r.src = ns.Font(r, 10, CI.DIM); r.src:SetPoint("LEFT", r.g, "RIGHT", 4, 0); r.src:SetPoint("RIGHT", r, "RIGHT", -64, 0)
    r.src:SetJustifyH("LEFT"); r.src:SetWordWrap(false)
    r.sun = CI.Btn(r, L("선입"), true, 30); r.sun:SetHeight(15); r.sun:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -32, 1)
    r.go = CI.Btn(r, L("위치"), false, 30); r.go:SetHeight(15); r.go:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 1)
    r.sun.t:SetFont(ns.FONT, 10, ""); r.go.t:SetFont(ns.FONT, 10, "")
    r.line = r:CreateTexture(nil, "BACKGROUND"); r.line:SetColorTexture(0.24, 0.19, 0.12, 0.8); r.line:SetHeight(1)
    r.line:SetPoint("BOTTOMLEFT", 0, -2); r.line:SetPoint("BOTTOMRIGHT", 0, -2)
    r:SetScript("OnEnter", function(self)
        if not self.id then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.id)
        if self.srcFull then GameTooltip:AddLine(" "); GameTooltip:AddLine(self.srcFull, 1, 0.82, 0, true) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.sun:HookScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(L("르엘 던전에서 미리 선입으로 골라 둬요"), 1, 1, 1); GameTooltip:Show() end)
    P.rows[i] = r
    return r
end
function CI.PaintPanel()
    local d = CI.DB()
    local cf = _G.CharacterFrame
    if not cf then return end
    local P = CI.BuildPanel()
    if not P then return end
    CI.tab:SetShown(d.panel and true or false)
    if not d.panel then CI.side = false end
    if not (CI.side and cf:IsShown()) then CI.HideSide(); return end
    if not P:IsShown() then CI.ShowSide(); return end
    local W = math.max(150, P:GetWidth() or 190)
    local ok, info = pcall(ns.BiSCharInfo or function() end)
    if not ok or type(info) ~= "table" then info = nil end
    local role = ns.GearRole and ns.GearRole() or "melee"
    P.role:SetText(ns.GearRoleName and L(ns.GearRoleName[role] or "") or "")
    if not P.bar then
        P.bar = CI.Bar(P, W - 16, { 1, 0.82, 0 }); P.bar:SetPoint("TOPLEFT", 8, -66)
        P.hit = CI.Bar(P, W - 16, { 0.54, 0.77, 1 })
    end
    if info and info.score > 0 then
        P.score:SetText(BreakUpLargeNumbers and BreakUpLargeNumbers(math.floor(info.score + 0.5)) or tostring(math.floor(info.score + 0.5)))
        local p = info.best > 0 and info.score / info.best or 1
        P.pct:SetText((L("BiS 의 %d%%")):format(math.floor(math.min(1, p) * 100 + 0.5)))
        P.bar:Set(p)
    else
        P.score:SetText("-"); P.pct:SetText(L("르엘 BiS 자료가 없어요")); P.bar:Set(0)
    end
    local y = -80
    -- 적중
    local spell = role == "caster" or role == "healer"
    local cap = spell and 17 or 8
    local hp = ns.GearHitPct and ns.GearHitPct(role)
    if hp and role ~= "healer" then
        P.hitL:ClearAllPoints(); P.hitL:SetPoint("TOPLEFT", 8, y)
        P.hitL:SetText((spell and L("주문 적중 %.1f%% / %d%%") or L("적중 %.1f%% / %d%%")):format(hp, cap) .. (hp >= cap and ("  |cff5ad07a" .. L("상한") .. "|r") or ""))
        P.hit:ClearAllPoints(); P.hit:SetPoint("TOPLEFT", 8, y - 16); P.hit:Set(hp / cap)
        P.hitL:Show(); P.hit:Show(); P.hit.fill:Show()
        y = y - 30
    else P.hitL:Hide(); P.hit:Hide(); P.hit.fill:Hide() end
    -- 마부 · 수리
    local noE, rep = {}, {}
    for _, inv in pairs(CI.SLOTS) do
        local link = GetInventoryItemLink("player", inv)
        if link and CI.NeedEnchant(inv, link) then noE[#noE + 1] = { inv, CI.KO[inv] } end
        local du = CI.Durability(inv)
        if du and du < 0.3 then rep[#rep + 1] = { inv, L(CI.KO[inv]) .. " " .. math.floor(du * 100 + 0.5) .. "%" } end
    end
    table.sort(noE, function(a, b) return a[1] < b[1] end); table.sort(rep, function(a, b) return a[1] < b[1] end)
    local w = {}
    local function names(t) local o = {} for _, e in ipairs(t) do o[#o + 1] = L(e[2]) end return table.concat(o, " · ") end
    if #noE > 0 then w[#w + 1] = (L("마부 빠짐 %d칸 · %s")):format(#noE, names(noE)) end
    if #rep > 0 then w[#w + 1] = (L("수리 필요 %d칸 · %s")):format(#rep, names(rep)) end
    P.warn:SetWidth(W - 16); P.warn:SetText(table.concat(w, "\n"))
    P.warn:ClearAllPoints(); P.warn:SetPoint("TOPLEFT", 8, y - 4)
    if #w > 0 then y = y - 4 - P.warn:GetStringHeight() - 8 else y = y - 4 end
    P.uh:ClearAllPoints(); P.uh:SetPoint("TOPLEFT", 8, y)
    y = y - 20
    -- 다음 업그레이드
    local ups = info and info.ups or {}
    local room = math.floor(((P:GetHeight() or 360) + y) / 44)
    local n = math.min(#ups, math.max(0, room))
    for i = 1, n do
        local u = ups[i]
        local r = CI.Row(P, i)
        r.id = u.id; r.srcFull = u.src
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 8, y - (i - 1) * 44); r:SetWidth(W - 16)
        local nm, _, q, _, _, _, _, _, _, tex = CI.II(u.id)
        r.ic:SetTexture(tex or 134400)
        r.n:SetText((u.bis and "|cffffd100★|r " or "") .. L(u.slot or "") .. " · " .. (nm or ("#" .. u.id)))
        local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
        if c then r.n:SetTextColor(c.r, c.g, c.b) else r.n:SetTextColor(1, 1, 1) end
        -- 「+16점 · 전체 +4.4%」 (내 르엘 점수 전체에서 몇 % 오르나)
        local tot = info and info.score or 0
        local pct = tot > 0 and (u.pts / tot * 100) or nil
        r.g:SetText((u.empty and (L("빈 칸") .. " · ") or "") .. (L("+%d점")):format(math.floor(u.pts + 0.5)) .. (pct and (" · " .. (L("전체 +%s%%")):format(math.floor(pct * 10 + 0.5) / 10)) or ""))
        r.src:SetText(u.src or "")
        local canSun = u.key ~= nil and ns.DungeonPre ~= nil
        local canGo = u.key ~= nil and ns.BiSEntrance ~= nil and ns.BiSEntrance(u.key) ~= nil
        r.sun:SetShown(canSun); r.go:SetShown(canGo)
        r.src:SetPoint("RIGHT", r, "RIGHT", (canSun and -64) or (canGo and -32) or -2, 0)
        r.sun:SetScript("OnClick", function()
            if not u.key then return end
            if not ns.DungeonPre.Has(u.key, u.id) then ns.DungeonPre.Toggle(u.key, u.id) end
            if ns.DungeonSelect then ns.DungeonSelect(u.key) end
            if ns.DungeonOpen then ns.DungeonOpen("home") end
        end)
        r.go:SetScript("OnClick", function() if u.key and ns.BiSShowEntrance then ns.BiSShowEntrance(u.key) end end)
        r:Show()
    end
    for i = n + 1, #P.rows do P.rows[i]:Hide() end
    P.none:SetWidth(W - 16); P.none:ClearAllPoints(); P.none:SetPoint("TOPLEFT", 8, y)
    if #ups == 0 then P.none:SetText(info and L("지금 바로 낄 수 있는 업그레이드가 없어요 · 르엘 BiS 에서 목표를 확인해 보세요") or L("르엘 BiS 자료를 읽는 중이에요")); P.none:Show()
    else P.none:Hide() end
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
            cf:HookScript("OnShow", CI.Later)
            cf:HookScript("OnHide", function() if CI.P then CI.P:Hide() end end)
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

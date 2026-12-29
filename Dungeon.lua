-- LeelUI / Dungeon.lua
-- 르엘 던전: 던전 기능을 창 하나로 (D1 + D2 + D3)
--   D1 「던전」 탭: 던전 하나를 고르면 그 던전의 파티 글 · 우두머리별 드랍 · 내 BiS ★ · 선입이 한 화면에
--   D2 열 때 지금 상황에 맞는 탭 먼저: 파티 없음 → 파티 찾기 · 파티 → 선입 · 던전 안 → 던전
--   D3 들어가는 문 하나: 미니맵 단추 · /파찾 · /선입 · /르엘bis · 캐릭터 창 BiS 단추가 모두 이 창의 그 탭을 열어요
--   파티 찾기 · 선입 보드 · 르엘 BiS 창은 그대로 쓰고, 이 창 안에 붙여서 보여 줘요 (탭)
--   허브 → 설정 탭에서 끄면 예전처럼 따로 열려요

local ADDON, ns = ...
local L = function(s) return ns.L and ns.L(s) or s end
local C = ns.C
local WHITE = ns.WHITE or "Interface\\Buttons\\WHITE8x8"

local GOLD = { 1, 0.82, 0 }
local GOLD2 = { 0.85, 0.73, 0.42 }
local EDGE = { 0.66, 0.54, 0.31 }
local BG = { 0.07, 0.06, 0.055 }
local TXT = { 0.95, 0.93, 0.9 }
local DIM = { 0.62, 0.6, 0.57 }
local PINK = { 0.95, 0.62, 0.72 }
local BLUE = { 0.56, 0.69, 0.91 }
local ORANGE = { 0.95, 0.69, 0.49 }

local TOP = 64     -- 제목 줄 + 탭 줄
local PAD = 4

local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local function DB()
    ns.db.dungeon = ns.db.dungeon or {}
    local d = ns.db.dungeon
    if d.hub == nil then d.hub = true end
    if d.auto == nil then d.auto = true end
    return d
end
local function HubOn() return not (ns.db and ns.db.dungeon and ns.db.dungeon.hub == false) end
ns.DungeonHubOn = HubOn
-- 와우 모양 (파티 찾기 · 선입 · BiS 창 색): 접속할 때 한 번 정해요 (바꾸면 /reload)
local wowOn
function ns.WowOn()
    if wowOn == nil then
        if not ns.db then return false end
        wowOn = HubOn() and not (ns.db.dungeon and ns.db.dungeon.look == "leel")
    end
    return wowOn
end
ns.C_WOW = {
    acc = { 1, 0.82, 0 }, accHi = { 1, 0.9, 0.45 },
    edge = { 0.85, 0.7, 0.4, 0.45 }, tx2 = { 0.86, 0.8, 0.68 },
    plate = { 0.12, 0.1, 0.07, 0.9 }, ink = { 0.2, 0.12, 0.02 },
}

-- 원래 열기 함수 (이 파일보다 먼저 불러져요)
local oLFGOpen, oLFGToggle = ns.LFGBoardOpen, ns.LFGBoardToggle
local oSunip, oBiS = ns.SunipToggle, ns.BiSToggle
local oRollLog = ns.RollLog

----------------------------------------------------------------------
-- 작은 그림 도구 (와우 금테 모양)
----------------------------------------------------------------------
local function Tex(p, layer, c, a)
    local t = p:CreateTexture(nil, layer or "BACKGROUND"); t:SetTexture(WHITE)
    t:SetVertexColor(c[1], c[2], c[3], a or 1)
    return t
end
-- 테두리 네 줄 + 바탕
local function Box(f, fill, edge, ea, fa)
    local bg = Tex(f, "BACKGROUND", fill, fa or 1); bg:SetAllPoints()
    local lines = {}
    for i = 1, 4 do lines[i] = Tex(f, "BORDER", edge, ea or 1) end
    lines[1]:SetPoint("TOPLEFT"); lines[1]:SetPoint("TOPRIGHT"); lines[1]:SetHeight(1)
    lines[2]:SetPoint("BOTTOMLEFT"); lines[2]:SetPoint("BOTTOMRIGHT"); lines[2]:SetHeight(1)
    lines[3]:SetPoint("TOPLEFT"); lines[3]:SetPoint("BOTTOMLEFT"); lines[3]:SetWidth(1)
    lines[4]:SetPoint("TOPRIGHT"); lines[4]:SetPoint("BOTTOMRIGHT"); lines[4]:SetWidth(1)
    f.bg, f.lines = bg, lines
    f.SetEdge = function(_, c, a) for _, l in ipairs(lines) do l:SetVertexColor(c[1], c[2], c[3], a or 1) end end
    f.SetFill = function(_, c, a) bg:SetVertexColor(c[1], c[2], c[3], a or 1) end
    return f
end
local function Font(p, size, color)
    local fs = ns.Font(p, size, color or TXT)
    fs:SetJustifyH("LEFT"); fs:SetWordWrap(false)
    return fs
end
-- 와우 단추: 빨강 (중요) · 회색
local RED = { 0.52, 0.09, 0.07 }
local GRAY = { 0.2, 0.2, 0.2 }
local function Btn(p, text, red, w)
    local b = CreateFrame("Button", nil, p)
    b:SetSize(w or 58, 22)
    Box(b, red and RED or GRAY, red and GOLD2 or { 0.55, 0.55, 0.55 }, 1, 1)
    b.hi = Tex(b, "ARTWORK", { 1, 1, 1 }, 0); b.hi:SetPoint("TOPLEFT", 1, -1); b.hi:SetPoint("BOTTOMRIGHT", -1, 1)
    b.t = ns.Font(b, 11.5, red and GOLD or { 0.92, 0.92, 0.92 }); b.t:SetPoint("CENTER", 0, 0)
    b.SetLabel = function(self, s, isRed)
        self.t:SetText(s)
        if isRed ~= nil then
            self:SetFill(isRed and RED or GRAY, 1); self:SetEdge(isRed and GOLD2 or { 0.55, 0.55, 0.55 }, 1)
            self.t:SetTextColor(unpack(isRed and GOLD or { 0.92, 0.92, 0.92 }))
        end
    end
    b:SetLabel(text)
    b:SetScript("OnEnter", function(self) self.hi:SetVertexColor(1, 1, 1, 0.08) end)
    b:SetScript("OnLeave", function(self) self.hi:SetVertexColor(1, 1, 1, 0) end)
    return b
end
ns.DUI = { Tex = Tex, Box = Box, Font = Font, Btn = Btn }   -- DungeonQuest.lua 도 같은 단추 · 글씨
local function ClassRGB(file)
    local c = file and RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
    if c then return c.r, c.g, c.b end
    return 0.9, 0.9, 0.9
end
local function QColor(id)
    local q
    if C_Item and C_Item.GetItemQualityByID then local ok, r = pcall(C_Item.GetItemQualityByID, id); if ok then q = r end end
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end
local function ItemIcon(id)
    if C_Item and C_Item.GetItemIconByID then local ok, ic = pcall(C_Item.GetItemIconByID, id); if ok and ic then return ic end end
    return 134400
end
local function ItemName(id)
    if ns.SunipItemName then local n = ns.SunipItemName(id); if n then return n end end
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, n = pcall(f, id)
    if ok and n then return n end
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return L("불러오는 중…")
end

----------------------------------------------------------------------
-- 미리 선입 (P1): 파티 들어가기 전, 혼자일 때 [선입]으로 던전마다 여러 개 골라 두기
--   → 파티 글 [귓말] 누르면 「60레벨 조드 입니다. 선입 ○○, ○○ 파티 가능한가요?」 가 입력칸에 채워져요
----------------------------------------------------------------------
local PRE = {}
function PRE.List(key)
    local d = DB(); d.pre = d.pre or {}
    if not key then return {} end
    d.pre[key] = d.pre[key] or {}
    return d.pre[key]
end
function PRE.Toggle(key, id)
    local t = PRE.List(key)
    for i = #t, 1, -1 do if t[i] == id then table.remove(t, i); return false end end
    -- 선입은 보통 한 사람 한 개 → 다른 템을 누르면 바꿔요
    wipe(t); t[1] = id
    return true
end
function PRE.Has(key, id)
    for _, v in ipairs(PRE.List(key)) do if v == id then return true end end
    return false
end
-- 특성 줄임말 (한국 서버에서 흔히 쓰는 말) · 모르는 특성은 특성 이름 + 직업
PRE.AB = { [71] = "무전", [72] = "분전", [73] = "방전", [65] = "신기", [66] = "보기", [70] = "징기",
    [253] = "야냥", [254] = "격냥", [255] = "생냥", [259] = "암살", [260] = "무법", [261] = "잠행",
    [256] = "수사", [257] = "신사", [258] = "암사", [250] = "혈죽", [251] = "냉죽", [252] = "부죽",
    [262] = "정술", [263] = "고술", [264] = "복술", [62] = "비법", [63] = "화법", [64] = "냉법",
    [265] = "고흑", [266] = "악흑", [267] = "파흑", [268] = "양조", [270] = "운무", [269] = "풍운",
    [102] = "조드", [103] = "야드", [104] = "수드", [105] = "회드", [577] = "파멸악사", [581] = "복수악사",
    [1467] = "황폐", [1468] = "보존", [1473] = "증강" }
-- 와우 포에버처럼 전문화가 하나뿐인 판(이름 = 직업 이름)은 특성 계열(가장 많이 찍은 칸)로
PRE.TREE = { WARRIOR = { "무전", "분전", "방전" }, PALADIN = { "신기", "보기", "징기" }, HUNTER = { "야냥", "격냥", "생냥" },
    ROGUE = { "암살", "전투", "잠행" }, PRIEST = { "수사", "신사", "암사" }, SHAMAN = { "정술", "고술", "복술" },
    MAGE = { "비법", "화법", "냉법" }, WARLOCK = { "고흑", "악흑", "파흑" }, DRUID = { "조드", "야드", "회드" } }
function PRE.Tree()
    local best, bp = nil, 0
    if GetNumTalentTabs then
        local okN, n = pcall(GetNumTalentTabs)
        for i = 1, (okN and n or 0) do
            local pts = 0
            if GetNumTalents and GetTalentInfo then
                local okC, c = pcall(GetNumTalents, i)
                for j = 1, (okC and c or 0) do
                    local okT, _, _, _, _, rank = pcall(GetTalentInfo, i, j)
                    if okT and type(rank) == "number" then pts = pts + rank end
                end
            end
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
    if not best and ns.GearTraitPoints then
        local ok, tp = pcall(ns.GearTraitPoints)
        if ok and type(tp) == "table" then for i = 1, 3 do if (tp[i] or 0) > bp then best, bp = i, tp[i] end end end
    end
    return best
end
function PRE.Me()
    local okL, lv = pcall(UnitLevel, "player")
    local okC, cls, tag = pcall(UnitClass, "player")
    local ko = GetLocale() == "koKR"
    local spec
    -- 1) 전문화가 여러 개인 판: 전문화 번호로
    local okNS, nspec = pcall(GetNumSpecializations or function() return 0 end)
    if okNS and type(nspec) == "number" and nspec > 1 then
        local okS, idx = pcall(GetSpecialization)
        if okS and type(idx) == "number" and GetSpecializationInfo then
            local okI, sid, sname = pcall(GetSpecializationInfo, idx)
            if okI and sid then spec = (ko and PRE.AB[sid]) or (sname and okC and cls and (sname .. " " .. cls)) end
        end
    end
    -- 2) 특성 계열로 (포에버)
    if not spec and ko and okC and PRE.TREE[tag] then
        local t = PRE.Tree()
        if t then spec = PRE.TREE[tag][t] end
    end
    spec = spec or (okC and cls) or ""
    return (okL and tonumber(lv) or 0), spec
end
function PRE.Msg(key)
    local lv, spec = PRE.Me()
    local names = {}
    for _, id in ipairs(PRE.List(key)) do
        local n = ItemName(id)
        if n and n ~= L("불러오는 중…") then names[#names + 1] = n end
    end
    local RXt = ns.DungeonRX
    if RXt and RXt.Is(key) then
        local rn = RXt.Name(key)
        if #names > 0 then
            return (L("%d레벨 %s 입니다. %s 공대 가능한가요? 선입 %s")):format(lv, spec, rn or "", table.concat(names, ", "))
        end
        return (L("%d레벨 %s 입니다. %s 공대 가능한가요?")):format(lv, spec, rn or "")
    end
    if #names > 0 then
        return (L("%d레벨 %s 입니다. 선입 %s 파티 가능한가요?")):format(lv, spec, table.concat(names, ", "))
    end
    return (L("%d레벨 %s 입니다. 파티 가능한가요?")):format(lv, spec)
end
ns.DungeonPre = PRE
-- 귓말 입력칸에 채울 말 (지금 고른 던전 기준)
function ns.DungeonPreMsg(key)
    key = key or (ns.DungeonSelKey and ns.DungeonSelKey())
    if not key then return nil end
    return PRE.Msg(key)
end

----------------------------------------------------------------------
-- 창
----------------------------------------------------------------------
local S            -- 르엘 던전 창
local cur          -- 지금 탭
local docked       -- 지금 붙여 둔 창
local switching = false
local Paint        -- 던전 탭 다시 그리기 (아래에서)
local PaintNeed    -- 파티 글 한 줄 꾸미기 (아래에서)
local MiniMap, MiniMe   -- 머리 칸 작은 지역 지도 (아래에서)
local ClaimMenu         -- 선입 누구에게 (아래에서)
local ChanPopup         -- 파티찾기 채널 팝업 (아래에서)
local function ChanJoinRef(hide) if ns.DungeonChanJoin then ns.DungeonChanJoin(hide) end end
-- 파티찾기 채널 팝업 (르엘 던전 창 가운데)
local CP
function ChanPopup()
    if not CP then
        CP = CreateFrame("Frame", "LeelUI_DungeonChanPopup", S)
        CP:SetSize(380, 196); CP:SetPoint("CENTER", S, "CENTER", 0, 20)
        CP:SetFrameStrata("DIALOG"); CP:SetToplevel(true); CP:EnableMouse(true)
        Box(CP, { 0.1, 0.08, 0.06 }, GOLD2, 1, 0.98)
        local sh = CP:CreateTexture(nil, "BACKGROUND", nil, -8); sh:SetTexture(WHITE); sh:SetPoint("TOPLEFT", -4, 4); sh:SetPoint("BOTTOMRIGHT", 4, -4); sh:SetVertexColor(0, 0, 0, 0.6)
        local tb = Tex(CP, "ARTWORK", { 0.16, 0.12, 0.08 }, 1); tb:SetPoint("TOPLEFT", 1, -1); tb:SetPoint("TOPRIGHT", -1, -1); tb:SetHeight(30)
        CP.h = ns.Font(CP, 14, GOLD); CP.h:SetPoint("TOP", 0, -9); CP.h:SetText(L("파티찾기 채널 쓰실래요?"))
        CP.t = ns.Font(CP, 12, TXT); CP.t:SetPoint("TOPLEFT", 18, -44); CP.t:SetPoint("RIGHT", CP, "RIGHT", -18, 0)
        CP.t:SetJustifyH("LEFT"); CP.t:SetWordWrap(true); CP.t:SetSpacing(3)
        CP.t:SetText(L("지금 파티찾기 채널에 안 들어가 있어요.\n사람들이 파티 글을 가장 많이 올리는 곳이라, 들어가 있어야 채널 파티 글이 이 창에 떠요."))
        CP.b1 = Btn(CP, L("들어가고 채팅창엔 숨기기"), true, 344); CP.b1:SetHeight(26); CP.b1:SetPoint("BOTTOM", 0, 74)
        CP.b2 = Btn(CP, L("들어가고 채팅창에도 보이기"), false, 344); CP.b2:SetHeight(26); CP.b2:SetPoint("TOP", CP.b1, "BOTTOM", 0, -6)
        CP.b3 = Btn(CP, L("안 들어가기 · 다시 묻지 않기"), false, 344); CP.b3:SetHeight(26); CP.b3:SetPoint("TOP", CP.b2, "BOTTOM", 0, -6)
        CP.b1:SetScript("OnClick", function() DB().chanHide = true; ChanJoinRef(true); CP:Hide() end)
        CP.b2:SetScript("OnClick", function() DB().chanHide = nil; ChanJoinRef(false); CP:Hide() end)
        CP.b3:SetScript("OnClick", function() DB().chanNoNag = true; CP:Hide() end)
        local x = CreateFrame("Button", nil, CP); x:SetSize(20, 20); x:SetPoint("TOPRIGHT", -6, -5)
        x.t = ns.Font(x, 12, DIM); x.t:SetPoint("CENTER"); x.t:SetText("x")
        x:SetScript("OnClick", function() CP:Hide() end)
        tinsert(UISpecialFrames, "LeelUI_DungeonChanPopup")
    end
    CP:Show()
end

local TABS = {
    { id = "home", label = "던전" },
    { id = "sunip", label = "선입" },
    { id = "bis", label = "내 BiS" },
    { id = "log", label = "주사위 기록" },
    { id = "set", label = "설정" },
}
-- 다른 애드온이 붙이는 탭 (르엘 주사위 「주사위 기록」 · 르엘 UI 「내 BiS」 …)
--   LeelDungeon_AddTab({ id = "log", label = "주사위 기록", frame = function() return 창 end })
--   frame() 이 돌려준 창을 르엘 던전 창 안에 붙여요 (설정 탭 앞에 놓여요)
local EXT = {}
local MakeTabButtons     -- 아래에서
function ns.DungeonAddTab(t)
    if type(t) ~= "table" or not t.id or type(t.frame) ~= "function" then return false end
    EXT[t.id] = t
    for _, x in ipairs(TABS) do if x.id == t.id then return true end end   -- 이미 있는 탭이면 붙이는 법만 바꿔요
    local pos = #TABS + 1
    for i, x in ipairs(TABS) do if x.id == "set" then pos = i break end end
    table.insert(TABS, pos, { id = t.id, label = t.label or t.id })
    if S and MakeTabButtons then MakeTabButtons() end
    return true
end
_G.LeelDungeon_AddTab = function(t) return ns.DungeonAddTab(t) end
_G.LeelDungeon_Open = function(tab) if ns.DungeonOpen then ns.DungeonOpen(tab) end end

local HOME_W, HOME_H = 1120, 700
local RCOL = 300   -- 오른쪽 칸 (우두머리 · 템 / 대화 · 모집 글)
local HERO_H, MAP_W = 130, 420          -- 머리 칸 높이 · 작은 지도를 그리는 크기 (배지만큼 잘라서 보여요)
local BADGE_W, BADGE_H = 210, 104        -- 오른쪽 위 입구 지도 배지
local ROW_H = 44   -- 왼쪽 던전 줄 (던전 그림 띠)
local SET_W, SET_H = 700, 600

local function SavePos()
    if not S then return end
    local x, y = S:GetCenter()
    local top = S:GetTop()
    if not (x and top) then return end
    local ux = UIParent:GetCenter()
    local uh = UIParent:GetTop()
    DB().point = { x - ux, top - uh }
end
local function Fit(w, h)
    S:SetSize(w + PAD * 2, h + TOP + PAD)
end

local function Dock(fr)
    if not fr then return end
    if not fr.leelDockHooked then
        fr.leelDockHooked = true
        fr:HookScript("OnHide", function(self)
            if switching then return end
            if S and S:IsShown() and docked == self then S:Hide() end
        end)
        fr:HookScript("OnSizeChanged", function(self, w, h)
            if docked == self and S then Fit(w, h) end
        end)
    end
    fr:SetParent(S)
    fr:ClearAllPoints(); fr:SetPoint("TOPLEFT", S, "TOPLEFT", PAD, -TOP)
    fr.leelDocked = true
    if fr.SetMovable then fr:SetMovable(false) end
    fr:SetScript("OnDragStart", function() S:StartMoving() end)
    fr:SetScript("OnDragStop", function() S:StopMovingOrSizing(); SavePos() end)
    docked = fr
    Fit(fr:GetWidth(), fr:GetHeight())
end

local function PaintTabs()
    for _, b in ipairs(S.tabs) do
        local on = b.id == cur
        b:SetFill(on and { 0.17, 0.13, 0.08 } or { 0.1, 0.08, 0.06 }, 1)
        b:SetEdge(on and GOLD2 or { 0.36, 0.29, 0.18 }, 1)
        b.t:SetTextColor(unpack(on and GOLD or { 0.8, 0.73, 0.56 }))
    end
end

local function ShowTab(id)
    if not S then return end
    if id == "lfg" then id = "home" end   -- 파티 찾기는 「던전」 탭 안으로 들어왔어요
    switching = true
    cur = id
    local ext = EXT[id]
    if docked and not ((id == "lfg" and docked == _G.LeelUI_LFGBoard) or (id == "sunip" and docked == _G.LeelUI_Sunip) or (id == "bis" and docked == _G.LeelUI_BiS) or (id == "log" and docked == _G.LeelUI_RollLog) or (ext and docked == ext.cur)) then
        docked:Hide(); docked = nil
    end
    S.home:Hide(); S.set:Hide()
    if id == "sunip" then
        local fr = _G.LeelUI_Sunip
        if not (fr and fr:IsShown()) and oSunip then oSunip() end
        Dock(_G.LeelUI_Sunip)
    elseif id == "bis" then
        local fr = _G.LeelUI_BiS
        if not (fr and fr:IsShown()) and oBiS then oBiS() end
        Dock(_G.LeelUI_BiS)
    elseif id == "log" then
        if oRollLog then oRollLog(true) end
        Dock(_G.LeelUI_RollLog)
    elseif ext then
        -- 다른 애드온이 붙인 탭
        local ok, fr = pcall(ext.frame)
        if ok and fr then
            ext.cur = fr
            fr:Show()
            Dock(fr)
        else
            cur = "home"
            Fit(HOME_W, HOME_H); S.home:Show(); Paint()
        end
    elseif id == "set" then
        Fit(SET_W, SET_H); S.set:Show(); S.set.Paint()
    else
        cur = "home"
        Fit(HOME_W, HOME_H); S.home:Show(); Paint()
    end
    switching = false
    PaintTabs()
end

-- D2: 지금 상황에 맞는 탭
local function AutoTab()
    local d = DB()
    if d.pick == "lfg" then d.pick = "home" end
    if d.pick and d.pickT and time() - d.pickT < 300 then return d.pick end
    if d.auto == false then return d.pick or "home" end
    local inInst, kind = IsInInstance()
    local here = _G.LeelMap_CurrentDungeonKey and _G.LeelMap_CurrentDungeonKey()
    if inInst and here then return "home" end
    if IsInRaid and IsInRaid() then return "home" end
    -- 던전에서 막 나왔으면 (10분) 주사위 기록부터
    if ns.dungeonLeftAt and time() - ns.dungeonLeftAt < 600 then return "log" end
    -- 다른 애드온이 붙인 주사위 기록 탭 (르엘 주사위)
    if EXT.rolllog and ns.dungeonLeftAt and time() - ns.dungeonLeftAt < 600 then return "rolllog" end
    if IsInGroup() then return "sunip" end
    return "home"
end
do  -- 던전에서 나온 때 기억
    local wasIn = false
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function()
        local inInst, kind = IsInInstance()
        local nowIn = inInst and (kind == "party" or kind == "raid")
        if wasIn and not nowIn then ns.dungeonLeftAt = time() end
        if nowIn then ns.dungeonLeftAt = nil end
        wasIn = nowIn and true or false
    end)
end

-- 탭 줄 (다른 애드온이 탭을 붙이면 다시 그려요)
function MakeTabButtons()
    for _, b in ipairs(S.tabs) do b:Hide() end
    local prev
    for i, t in ipairs(TABS) do
        local b = S.tabs[i]
        if not b then
            b = CreateFrame("Button", nil, S); b:SetHeight(24)
            Box(b, { 0.1, 0.08, 0.06 }, { 0.36, 0.29, 0.18 }, 1, 1)
            b.t = ns.Font(b, 12.5, GOLD); b.t:SetPoint("CENTER", 0, 0)
            b:SetScript("OnClick", function(self)
                DB().pick = self.id; DB().pickT = time()
                ShowTab(self.id)
            end)
            S.tabs[i] = b
        end
        b.t:SetText(L(t.label))
        b:SetWidth(math.max(64, (b.t:GetStringWidth() or 40) + 28))
        b:ClearAllPoints()
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 10, -36) end
        b.id = t.id
        b:Show()
        prev = b
    end
    if cur then PaintTabs() end
end

local BuildHome, BuildSet
local function Build()
    S = CreateFrame("Frame", "LeelUI_Dungeon", UIParent)
    S:SetFrameStrata("HIGH"); S:SetFrameLevel(2); S:SetClampedToScreen(true)
    S:EnableMouse(true); S:SetMovable(true); S:RegisterForDrag("LeftButton")
    S:SetScript("OnDragStart", S.StartMoving)
    S:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePos() end)
    local pt = DB().point
    S:SetPoint("TOP", UIParent, "TOP", pt and pt[1] or 0, pt and pt[2] or -90)
    Fit(HOME_W, HOME_H)
    -- 금테 (바깥 두 겹) · 몸통은 비워 둬요 (붙인 창이 보이게)
    local o = CreateFrame("Frame", nil, S); o:SetAllPoints(); o:SetFrameLevel(S:GetFrameLevel())
    Box(o, BG, EDGE, 1, 0.97)
    local o2 = CreateFrame("Frame", nil, S); o2:SetPoint("TOPLEFT", 2, -2); o2:SetPoint("BOTTOMRIGHT", -2, 2)
    Box(o2, BG, { 0.36, 0.29, 0.18 }, 1, 0)
    -- 제목 줄
    local tb = Tex(S, "ARTWORK", { 0.16, 0.12, 0.08 }, 1); tb:SetPoint("TOPLEFT", 3, -3); tb:SetPoint("TOPRIGHT", -3, -3); tb:SetHeight(28)
    local tl = Tex(S, "ARTWORK", EDGE, 1); tl:SetPoint("TOPLEFT", 3, -31); tl:SetPoint("TOPRIGHT", -3, -31); tl:SetHeight(1)
    S.title = ns.Font(S, 14, GOLD); S.title:SetPoint("TOP", 0, -10); S.title:SetText(L("르엘 던전"))
    local x = CreateFrame("Button", nil, S); x:SetSize(20, 20); x:SetPoint("TOPRIGHT", -7, -7)
    Box(x, { 0.55, 0.1, 0.08 }, GOLD2, 1, 1)
    x.t = ns.Font(x, 12, GOLD); x.t:SetPoint("CENTER", 0, 0); x.t:SetText("x")
    x:SetScript("OnClick", function() S:Hide() end)
    -- 탭 줄
    S.tabs = {}
    MakeTabButtons()
    local tl2 = Tex(S, "ARTWORK", { 0.36, 0.29, 0.18 }, 1); tl2:SetPoint("TOPLEFT", 3, -(TOP - 3)); tl2:SetPoint("TOPRIGHT", -3, -(TOP - 3)); tl2:SetHeight(1)
    tinsert(UISpecialFrames, "LeelUI_Dungeon")
    S:SetScript("OnHide", function()
        switching = true
        if docked then docked:Hide(); docked = nil end
        switching = false
    end)
    BuildHome(); BuildSet()
    S:Hide()
end

local function Open(tab)
    if not S then Build() end
    S:Show()
    ShowTab(tab or AutoTab())
end
local function Toggle(tab)
    if S and S:IsShown() and (not tab or cur == tab) then S:Hide() return end
    Open(tab)
end
ns.DungeonOpen = Open
ns.DungeonToggle = Toggle

----------------------------------------------------------------------
-- D1 「던전」 탭
----------------------------------------------------------------------
local selKey
local dscroll, bscroll, pscroll = 0, 0, 0
local LW = 236
local bisCache = {}   -- [던전] = 내 BiS 템 수 (창 열 때 다시 셈)

----------------------------------------------------------------------
-- 공격대 (R1): 왼쪽 [던전 | 공격대] · 모집 글의 인원 · 출발 시간 · 글에 적힌 선입
----------------------------------------------------------------------
local RX = {}
ns.DungeonRX = RX
-- 와우 포에버 새 공격대 (지도 자료에 아직 없어요 · 이름만) · 지금 열린 공격대 = 지하 심굴 · 하이잘 정상 · 오닉시아
RX.EXTRA = {
    { key = "barrowdeeps", ko = "지하 심굴", en = "Barrow Deeps", lv = { 60, 60 }, raid = true },
    { key = "hyjalsummit", ko = "하이잘 정상", en = "Hyjal Summit", lv = { 60, 60 }, raid = true },
}
ns.DungeonExtra = RX.EXTRA
RX.NOW = { barrowdeeps = 1, hyjalsummit = 2, onyxia = 3 }
function RX.All()
    local LD = _G.LeelMapDungeonData
    local all = {}
    for _, d in ipairs(RX.EXTRA) do all[#all + 1] = d end
    if LD then for _, d in ipairs(LD.dungeons) do if d.raid then all[#all + 1] = d end end end
    return all
end
function RX.Set()
    if RX.set then return RX.set end
    if not _G.LeelMapDungeonData then return {} end
    RX.set = {}
    for i, d in ipairs(RX.All()) do RX.set[d.key] = i end
    return RX.set
end
function RX.Is(key) return key ~= nil and RX.Set()[key] ~= nil end
RX.SIZE = { barrowdeeps = 10, hyjalsummit = 20, zulgurub = 20, ruinsofahnqiraj = 20 }
function RX.Size(key) return RX.SIZE[key] or 40 end
function RX.Tab() return DB().tab == "raid" and "raid" or "dungeon" end
function RX.Name(key)
    for _, d in ipairs(RX.All()) do if d.key == key then return (ns.EnOn and ns.EnOn()) and d.en or d.ko end end
end
-- 위 = 지금 포에버에 열린 공격대 · 아래 = 예전 공격대 (모집 글이 있을 때만)
function RX.Raids()
    local now, old = {}, {}
    for i, d in ipairs(RX.All()) do
        local e = { key = d.key, name = (ns.EnOn and ns.EnOn()) and d.en or d.ko, lo = d.lv and d.lv[1] or 60, hi = d.lv and d.lv[2] or 60, ord = RX.NOW[d.key] or (10 + i), raid = true }
        if RX.NOW[d.key] then now[#now + 1] = e
        elseif ns.LFGPostsFor and #ns.LFGPostsFor(d.key) > 0 then old[#old + 1] = e end
    end
    return now, old
end
-- 글에서 「31/40」 (공대 크기만 · 10 · 20 · 25 · 40)
function RX.Count(text)
    if type(text) ~= "string" then return nil end
    for a, b in text:gmatch("(%d+)%s*/%s*(%d+)") do
        a, b = tonumber(a), tonumber(b)
        if (b == 10 or b == 20 or b == 25 or b == 40) and a >= 1 and a <= b then return a, b end
    end
    return nil
end
-- 출발 시간: 「21:00」 · 「9시 반」 · 「21시 30분」 · 「바로 · 즉출 · 지금 출발」
function RX.When(text)
    if type(text) ~= "string" then return nil end
    local hh, mm = text:match("(%d%d?):(%d%d)")
    if hh and tonumber(hh) <= 24 and tonumber(mm) < 60 then return (L("%s 출발")):format(hh .. ":" .. mm) end
    local h2, rest = text:match("(%d%d?)%s*시%s*(%S*)")
    if h2 and tonumber(h2) <= 24 then
        local m2 = rest and rest:match("^(%d%d?)%s*분")
        if m2 then return (L("%s 출발")):format(h2 .. ":" .. (#m2 == 1 and ("0" .. m2) or m2)) end
        if rest and rest:find("^반") then return (L("%s 출발")):format(h2 .. ":30") end
        return (L("%s 출발")):format(h2 .. L("시"))
    end
    for _, w in ipairs({ "즉출", "바로출발", "바로 출발", "지금출발", "지금 출발" }) do
        if text:find(w, 1, true) then return L("바로 출발") end
    end
    return nil
end
-- 글에 적힌 선입 (파티 채팅 목록 읽기와 같은 방법 · 같은 글은 한 번만)
RX.sun = {}
function RX.Sunip(key, text)
    if type(text) ~= "string" or not text:find("선입") or not ns.SunipParseList then return nil end
    local ck = (key or "?") .. "\1" .. text
    if RX.sun[ck] == nil then
        local ok, list = pcall(ns.SunipParseList, text)
        RX.sun[ck] = (ok and type(list) == "table" and #list > 0) and list or false
    end
    return RX.sun[ck] or nil
end

local function Dungeons()
    local list = ns.BiSSunipDungeons and ns.BiSSunipDungeons() or {}
    local lvl = UnitLevel("player") or 60
    local fit, rest = {}, {}
    for _, d in ipairs(list) do
        if RX.Is(d.key) then -- 공격대는 [공격대] 쪽으로
        elseif d.lo <= lvl + 2 and d.hi >= lvl - 1 then fit[#fit + 1] = d else rest[#rest + 1] = d end
    end
    return fit, rest
end
-- 파티 글 수 (같은 사람의 채널 글 + 블리자드 파티는 하나로)
local function PostCount(key)
    if not ns.LFGPostsFor then return 0 end
    local seen, n = {}, 0
    for _, p in ipairs(ns.LFGPostsFor(key)) do
        local k = p.who or tostring(p)
        if not seen[k] then seen[k] = true; n = n + 1 end
    end
    return n
end
local function BisCount(key, g)
    if bisCache[key] then return bisCache[key] end
    local n = 0
    if g and ns.BiSSunipBosses then
        for _, b in ipairs(ns.BiSSunipBosses(key)) do
            for _, id in ipairs(b.items) do if g[id] then n = n + 1 end end
        end
    end
    bisCache[key] = n
    return n
end

local function Pill(p)
    local f = CreateFrame("Frame", nil, p); f:SetSize(40, 15)
    f.bg = Tex(f, "BACKGROUND", BLUE, 0.25); f.bg:SetAllPoints()
    f.t = ns.Font(f, 10, TXT); f.t:SetPoint("CENTER", 0, 0)
    f.Set = function(self, text, c)
        self.t:SetText(text); self.t:SetTextColor(c[1], c[2], c[3])
        self.bg:SetVertexColor(c[1] * 0.35, c[2] * 0.35, c[3] * 0.35, 0.9)
        self:SetWidth((self.t:GetStringWidth() or 30) + 12)
    end
    return f
end

function BuildHome()
    local h = CreateFrame("Frame", nil, S); h:SetPoint("TOPLEFT", PAD, -TOP); h:SetSize(HOME_W, HOME_H)
    S.home = h
    -- 왼쪽 던전 목록
    local left = CreateFrame("Frame", nil, h); left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT"); left:SetWidth(LW)
    Box(left, { 0.09, 0.075, 0.06 }, { 0.24, 0.19, 0.12 }, 1, 1)
    left:EnableMouseWheel(true)
    left:SetScript("OnMouseWheel", function(_, d) dscroll = math.max(0, dscroll - d * 2); Paint() end)
    h.left = left; h.drows = {}
    -- 던전 검색 (이름 · 영어 · 줄임말 · 초성 ㄱㄹㅇㅇ)
    -- [던전 | 공격대]
    h.tabs = {}
    local tw = (LW - 16 - 3) / 2
    for i, e in ipairs({ { "dungeon", "던전" }, { "raid", "공격대" } }) do
        local b = CreateFrame("Button", nil, left); b:SetSize(tw, 22)
        Box(b, { 0.08, 0.065, 0.05 }, { 0.36, 0.29, 0.18 }, 1, 1)
        b.t = ns.Font(b, 12, DIM); b.t:SetPoint("CENTER", 0, 0); b.t:SetText(L(e[2]))
        b:SetPoint("TOPLEFT", 8 + (i - 1) * (tw + 3), -8)
        b.mode = e[1]
        b:SetScript("OnClick", function(self)
            if RX.Tab() == self.mode then return end
            DB().tab = self.mode
            if ns.LFGPreClear then ns.LFGPreClear() end
            selKey = nil; dscroll = 0; pscroll = 0; bscroll = 0
            Paint()
        end)
        h.tabs[i] = b
    end
    local sb = CreateFrame("EditBox", nil, left); sb:SetPoint("TOPLEFT", 8, -36); sb:SetPoint("TOPRIGHT", -8, -36); sb:SetHeight(26)
    Box(sb, { 0.04, 0.035, 0.03 }, { 0.45, 0.37, 0.22 }, 1, 1)
    sb:SetAutoFocus(false); sb:SetFont(ns.FONT, 12.5, ""); sb:SetTextInsets(26, 22, 0, 0); sb:SetMaxLetters(30)
    sb.ic = sb:CreateTexture(nil, "OVERLAY"); sb.ic:SetSize(13, 13); sb.ic:SetPoint("LEFT", 8, 0)
    if not pcall(sb.ic.SetAtlas, sb.ic, "common-search-magnifyingglass") then sb.ic:SetTexture("Interface\\Common\\UI-Searchbox-Icon") end
    sb.ic:SetVertexColor(0.85, 0.75, 0.5)
    sb.ph = Font(sb, 12, { 0.5, 0.46, 0.4 }); sb.ph:SetPoint("LEFT", 26, 0); sb.ph:SetText(L("던전 검색 (초성도 돼요)"))
    sb.x = CreateFrame("Button", nil, sb); sb.x:SetSize(18, 18); sb.x:SetPoint("RIGHT", -3, 0)
    sb.x.t = ns.Font(sb.x, 12, DIM); sb.x.t:SetPoint("CENTER"); sb.x.t:SetText("x")
    sb.x:SetScript("OnClick", function() sb:SetText(""); sb:ClearFocus() end)
    sb:SetScript("OnTextChanged", function(self)
        local tx = self:GetText() or ""
        self.ph:SetShown(tx == ""); self.x:SetShown(tx ~= "")
        h.q = tx; dscroll = 0
        Paint()
    end)
    sb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    sb:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        -- 엔터 = 맨 위 던전 고르기
        local r = h.drows[1]
        if r and r:IsShown() and r.key then r:Click() end
    end)
    sb.x:Hide()
    h.sb = sb
    -- 정렬: 레벨 · 파티 많은 · BiS 많은 · 이름
    h.sorts = {}
    local SORTS = { { "lv", "레벨" }, { "party", "파티" }, { "bis", "BiS" }, { "name", "이름" } }
    local sw = (LW - 16 - 3 * 3) / 4
    for i, e in ipairs(SORTS) do
        local b = CreateFrame("Button", nil, left); b:SetSize(sw, 20)
        Box(b, { 0.08, 0.065, 0.05 }, { 0.36, 0.29, 0.18 }, 1, 1)
        b.t = ns.Font(b, 11, DIM); b.t:SetPoint("CENTER", 0, 0); b.t:SetText(L(e[2]))
        b:SetPoint("TOPLEFT", 8 + (i - 1) * (sw + 3), -66)
        b.mode = e[1]
        b:SetScript("OnClick", function(self) DB().sort = self.mode; dscroll = 0; Paint() end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            local tip = { lv = "레벨 낮은 순", party = "지금 파티 글이 많은 순", bis = "내 BiS 템이 많은 순", name = "이름 순" }
            GameTooltip:SetText(L(tip[self.mode]), 1, 1, 1); GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        h.sorts[i] = b
    end
    -- 오른쪽 머리
    -- Z1: 머리 칸 전체 = 던전 그림 배너 · 이름 · 칩은 그림 위 · 작은 입구 지도는 오른쪽 위 배지
    local hero = CreateFrame("Frame", nil, h); hero:SetPoint("TOPLEFT", LW + 10, -8); hero:SetPoint("TOPRIGHT", -10, -8); hero:SetHeight(HERO_H)
    Box(hero, { 0.1, 0.08, 0.05 }, { 0.42, 0.34, 0.2 }, 1, 1)
    hero.art = hero:CreateTexture(nil, "BACKGROUND", nil, 1); hero.art:SetPoint("TOPLEFT", 1, -1); hero.art:SetPoint("BOTTOMRIGHT", -1, 1)
    hero.shade = hero:CreateTexture(nil, "BACKGROUND", nil, 2); hero.shade:SetTexture(WHITE); hero.shade:SetPoint("TOPLEFT", 1, -1); hero.shade:SetPoint("BOTTOMRIGHT", -1, 1)
    if not (hero.shade.SetGradient and CreateColor and pcall(hero.shade.SetGradient, hero.shade, "VERTICAL", CreateColor(0.04, 0.03, 0.02, 0.95), CreateColor(0.04, 0.03, 0.02, 0.12))) then hero.shade:SetVertexColor(0.04, 0.03, 0.02, 0.6) end
    hero.shade2 = hero:CreateTexture(nil, "BACKGROUND", nil, 3); hero.shade2:SetTexture(WHITE); hero.shade2:SetPoint("TOPLEFT", 1, -1); hero.shade2:SetPoint("BOTTOMLEFT", 1, 1); hero.shade2:SetWidth(420)
    if not (hero.shade2.SetGradient and CreateColor and pcall(hero.shade2.SetGradient, hero.shade2, "HORIZONTAL", CreateColor(0.04, 0.03, 0.02, 0.55), CreateColor(0.04, 0.03, 0.02, 0))) then hero.shade2:Hide() end
    hero.name = hero:CreateFontString(nil, "OVERLAY"); hero.name:SetFont(ns.FONT, 26, ""); hero.name:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    hero.name:SetShadowColor(0, 0, 0, 1); hero.name:SetShadowOffset(2, -2); hero.name:SetJustifyH("LEFT")
    hero.name:SetPoint("BOTTOMLEFT", 18, 42)
    -- 칩: 레벨 · 우두머리 · 지역 · 내 BiS · 파티
    hero.chips = {}
    for i = 1, 6 do
        local c = CreateFrame("Frame", nil, hero); c:SetHeight(20)
        Box(c, { 0, 0, 0 }, GOLD, 0.45, 0.5)
        c.t = ns.Font(c, 11.5, { 1, 0.9, 0.63 }); c.t:SetPoint("CENTER", 0, 0)
        if i == 1 then c:SetPoint("BOTTOMLEFT", 18, 13) else c:SetPoint("LEFT", hero.chips[i - 1], "RIGHT", 5, 0) end
        c:Hide()
        hero.chips[i] = c
    end
    hero.SetChips = function(list)
        for i, c in ipairs(hero.chips) do
            local e = list[i]
            if e then
                c.t:SetText(e[1]); local col = e[2] or { 1, 0.9, 0.63 }
                c.t:SetTextColor(col[1], col[2], col[3]); c:SetEdge(e[3] or GOLD, 0.5)
                c:SetWidth((c.t:GetStringWidth() or 30) + 18); c:Show()
            else c:Hide() end
        end
    end
    -- 단추: [위치] [퀘스트] [파티 찾기] [대화] [내 파티 올리기]
    hero.find = Btn(hero, L("내 파티 올리기"), true, 104); hero.find:SetPoint("BOTTOMRIGHT", -14, 13)
    hero.chat = Btn(hero, L("대화"), false, 64); hero.chat:SetPoint("RIGHT", hero.find, "LEFT", -6, 0)
    hero.drop = Btn(hero, L("파티 찾기"), false, 72); hero.drop:SetPoint("RIGHT", hero.chat, "LEFT", -6, 0)
    hero.quest = Btn(hero, L("퀘스트"), false, 64); hero.quest:SetPoint("RIGHT", hero.drop, "LEFT", -6, 0)
    -- 퀘스트 = 아래 몸통 전체를 퀘스트 화면으로 (다시 누르면 파티 글로)
    hero.quest:SetScript("OnClick", function()
        DB().qtop = not DB().qtop
        local M = _G.LeelUI_LFGChat
        if DB().qtop and M and M:IsShown() then M:Hide() end
        Paint()
    end)
    hero.loc = Btn(hero, L("위치"), false, 58); hero.loc:SetPoint("RIGHT", hero.quest, "LEFT", -6, 0)
    -- 큰 지도가 이 창 뒤로 숨지 않게: 잠깐 접었다가 지도를 닫으면 다시 열어요 (퀘스트 [지도]도 같이 써요)
    ns.DungeonMapPeek = function(fn)
        S.backAfterMap = true
        S:Hide()
        pcall(fn)
        local wm = _G.WorldMapFrame
        if wm and not S.mapHooked then
            S.mapHooked = true
            wm:HookScript("OnHide", function()
                -- Esc로 닫으면 같은 순간 Esc가 이 창도 닫아서, 조금 뒤에 열어요
                if S.backAfterMap then S.backAfterMap = false; C_Timer.After(0.1, function() Open("home") end) end
            end)
        end
        if not (wm and wm:IsShown()) then S.backAfterMap = false; S:Show() end
    end
    hero.loc:SetScript("OnClick", function()
        if not (selKey and ns.BiSShowEntrance) then return end
        ns.DungeonMapPeek(function() ns.BiSShowEntrance(selKey) end)
    end)
    hero.loc:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(L("던전 입구"), 1, 0.82, 0)
        local mm = hero.mm
        if mm and mm.zText then GameTooltip:AddLine(mm.zText, 1, 1, 1) end
        if mm and mm.dText then GameTooltip:AddLine(mm.dText, 0.7, 0.85, 1) end
        local em, ex = nil, nil
        if selKey and ns.BiSEntrance then em, ex = ns.BiSEntrance(selKey) end
        if ex then GameTooltip:AddLine(L("누르면 큰 지도를 열고 입구에 핀을 꽂아요"), 0.75, 0.75, 0.75, true)
        elseif em then GameTooltip:AddLine(L("누르면 큰 지도에서 그 지역을 열어요"), 0.75, 0.75, 0.75, true) end
        if not ex then GameTooltip:AddLine(L("던전에 한 번 들어가면 입구 자리를 기억해요"), 0.56, 0.86, 0.61, true) end
        GameTooltip:Show()
    end)
    hero.loc:HookScript("OnLeave", function() GameTooltip:Hide() end)
    -- 지금 오른쪽 칸에 떠 있는 것 = 그 단추가 켜진 모양 (금테 · 밑줄)
    for _, b in ipairs({ hero.drop, hero.quest, hero.chat, hero.find }) do
        b.act = b:CreateTexture(nil, "OVERLAY"); b.act:SetTexture(WHITE); b.act:SetHeight(2)
        b.act:SetPoint("BOTTOMLEFT", 1, 1); b.act:SetPoint("BOTTOMRIGHT", -1, 1); b.act:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1); b.act:Hide()
    end
    hero.PaintBtns = function()
        local M = _G.LeelUI_LFGChat
        local mOn = M and M:IsVisible()
        local mode = mOn and M.mode or nil
        local un = ns.LFGUnread and ns.LFGUnread() or 0
        local qOn = DB().qtop and ns.DQPaint and true or false
        local st = { [hero.drop] = not mOn and not qOn, [hero.quest] = qOn and not mOn, [hero.chat] = mode == "chat", [hero.find] = mode == "post" }
        -- 고른 것 = 빨간 단추 · 나머지 = 회색 (안 읽은 귓말이 있으면 [대화] 글씨만 분홍)
        for b, on in pairs(st) do
            b.act:Hide()
            if on then
                b:SetFill(RED, 1); b:SetEdge(GOLD2, 1); b.t:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
            else
                b:SetFill(GRAY, 1); b:SetEdge({ 0.55, 0.55, 0.55 }, 1)
                if b == hero.chat and un > 0 then b.t:SetTextColor(1, 0.62, 0.72) else b.t:SetTextColor(0.92, 0.92, 0.92) end
            end
        end
        hero.chat.t:SetText(un > 0 and (L("대화") .. " " .. un) or L("대화"))
    end
    local hacc = 0
    hero:SetScript("OnUpdate", function(_, el) hacc = hacc + el; if hacc > 0.15 then hacc = 0; hero.PaintBtns() end end)
    -- 드랍템 = 오른쪽 칸을 우두머리 · 나오는 템으로 (대화 · 모집 글을 닫아요)
    hero.drop:SetScript("OnClick", function()
        local M = _G.LeelUI_LFGChat
        if M and M:IsShown() then M:Hide() end
        if h.bb then h.bb:Show() end
        if DB().qtop then DB().qtop = false; Paint() end
    end)
    -- 작은 입구 지도 배지 (오른쪽 위)
    local mm = CreateFrame("Button", nil, hero); mm:SetPoint("RIGHT", -12, 0); mm:SetSize(BADGE_W, BADGE_H)
    mm:SetClipsChildren(true)
    mm.bg = Tex(mm, "BACKGROUND", { 0.09, 0.08, 0.06 }, 1); mm.bg:SetAllPoints()
    mm.c = CreateFrame("Frame", nil, mm); mm.c:SetSize(MAP_W, MAP_W * 2 / 3); mm.c:SetFrameLevel(mm:GetFrameLevel() + 1)
    mm.tiles = {}
    mm.dim = mm.c:CreateTexture(nil, "BACKGROUND", nil, 5); mm.dim:SetTexture(WHITE); mm.dim:SetVertexColor(0, 0, 0, 0); mm.dim:SetAllPoints()
    -- 글씨 · 띠는 지도 위 덮개에
    mm.ov = CreateFrame("Frame", nil, mm); mm.ov:SetAllPoints(); mm.ov:SetFrameLevel(mm:GetFrameLevel() + 3)
    Box(mm.ov, GOLD2, { 0.8, 0.65, 0.37 }, 1, 0)
    local M2 = ns.MEDIA or "Interface\\AddOns\\LeelUI\\media\\"
    -- 입구 = 게임 세계 지도의 던전 표시 모양 + 아래 레벨 (54-60)
    mm.glow = mm.c:CreateTexture(nil, "OVERLAY", nil, 1); mm.glow:SetTexture(M2 .. "circle"); mm.glow:SetSize(34, 34); mm.glow:SetVertexColor(0.5, 0.9, 1, 0.3); mm.glow:SetBlendMode("ADD")
    mm.pin = mm.c:CreateTexture(nil, "OVERLAY", nil, 3); mm.pin:SetSize(22, 22)
    local pinOk = false
    for _, at in ipairs({ "Dungeon", "worldquest-icon-dungeon", "Raid" }) do
        if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(at) and pcall(mm.pin.SetAtlas, mm.pin, at) then pinOk = true; break end
    end
    if not pinOk then mm.pin:SetTexture(M2 .. "ring_thin"); mm.pin:SetVertexColor(0.45, 0.85, 0.95, 1) end
    mm.pinRim = mm.c:CreateTexture(nil, "OVERLAY", nil, 2); mm.pinRim:SetTexture(M2 .. "circle"); mm.pinRim:SetSize(16, 16); mm.pinRim:SetVertexColor(0.05, 0.12, 0.14, pinOk and 0 or 0.9)
    mm.lvl = mm.c:CreateFontString(nil, "OVERLAY"); mm.lvl:SetFont(ns.FONT, 11.5, "OUTLINE"); mm.lvl:SetTextColor(1, 0.86, 0.25)
    mm.me = mm.c:CreateTexture(nil, "OVERLAY", nil, 4); mm.me:SetSize(22, 22)
    mm.me:SetTexture("Interface\\Minimap\\MinimapArrow")
    mm.line = mm.c.CreateLine and mm.c:CreateLine(nil, "OVERLAY", nil, 1)
    if mm.line then mm.line:SetThickness(2); mm.line:SetColorTexture(1, 0.82, 0, 0.55) end
    mm.zn = Font(mm.ov, 12, GOLD); mm.zn:SetPoint("TOPLEFT", 8, -6); mm.zn:SetPoint("RIGHT", mm, "RIGHT", -8, 0)
    mm.cap = Font(mm.ov, 11.5, TXT); mm.cap:SetPoint("BOTTOMLEFT", 8, 6)
    mm.hint = Font(mm.ov, 11, GOLD); mm.hint:SetPoint("BOTTOMRIGHT", -8, 6); mm.hint:SetJustifyH("RIGHT"); mm.hint:SetText(L("누르면 큰 지도"))
    for _, f in ipairs({ mm.zn, mm.cap, mm.hint }) do f:SetShadowColor(0, 0, 0, 1); f:SetShadowOffset(1, -1) end
    mm.capBg = Tex(mm.ov, "ARTWORK", { 0, 0, 0 }, 0.55); mm.capBg:SetPoint("BOTTOMLEFT", 1, 1); mm.capBg:SetPoint("BOTTOMRIGHT", -1, 1); mm.capBg:SetHeight(17)
    mm.zn:Hide(); mm.hint:Hide()
    mm.cap:ClearAllPoints(); mm.cap:SetPoint("BOTTOM", 0, 3); mm.cap:SetJustifyH("CENTER"); mm.cap:SetFont(ns.FONT, 10.5, "")
    mm:SetScript("OnClick", function() if selKey and ns.BiSShowEntrance then ns.BiSShowEntrance(selKey) end end)
    mm:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(L("던전 입구"), 1, 0.82, 0)
        if self.zText then GameTooltip:AddLine(self.zText, 1, 1, 1) end
        if self.dText then GameTooltip:AddLine(self.dText, 0.7, 0.85, 1) end
        local em, ex = nil, nil
        if selKey and ns.BiSEntrance then em, ex = ns.BiSEntrance(selKey) end
        if ex then GameTooltip:AddLine(L("누르면 큰 지도를 열고 입구에 핀을 꽂아요"), 0.75, 0.75, 0.75, true)
        elseif em then GameTooltip:AddLine(L("누르면 큰 지도에서 그 지역을 열어요"), 0.75, 0.75, 0.75, true) end
        if not ex then GameTooltip:AddLine(L("던전에 한 번 들어가면 입구 자리를 기억해요"), 0.56, 0.86, 0.61, true) end
        GameTooltip:Show()
    end)
    mm:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local macc = 0
    mm:SetScript("OnUpdate", function(_, el) macc = macc + el; if macc > 0.2 then macc = 0; MiniMe() end end)
    hero.mm = mm
    mm:Hide()   -- 머리 칸 지도는 뺐어요 · [위치]가 큰 지도로 (거리 · 지역은 계속 계산해 툴팁에)
    hero.find:SetScript("OnClick", function()
        if DB().qtop then DB().qtop = false; Paint() end
        if ns.LFGSelect then ns.LFGSelect(selKey) end
        if ns.LFGPost then ns.LFGPost(selKey) end
    end)
    hero.chat:SetScript("OnClick", function()
        if DB().qtop then DB().qtop = false; Paint() end
        local M = _G.LeelUI_LFGChat
        if M and M:IsShown() and M.mode == "chat" then M:Hide() elseif ns.LFGChatOpen then ns.LFGChatOpen() end
    end)
    h.hero = hero
    -- 파티 글 칸
    local colW = HOME_W - LW - 30 - RCOL
    local pb = CreateFrame("Frame", nil, h); pb:SetPoint("TOPLEFT", hero, "BOTTOMLEFT", 0, -10); pb:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", LW + 10, 10); pb:SetWidth(colW)
    Box(pb, { 0.085, 0.07, 0.055 }, { 0.24, 0.19, 0.12 }, 1, 1)
    pb.h = Font(pb, 13.5, GOLD); pb.h:SetPoint("TOPLEFT", 12, -10); pb.h:SetText(L("파티 글"))
    pb.re = Btn(pb, L("새로 찾기"), false, 70); pb.re:SetHeight(20); pb.re:SetPoint("TOPRIGHT", -8, -7)
    pb.re:SetScript("OnClick", function() if ns.LFGSearchClick then ns.LFGSearchClick() end end)
    pb.re:HookScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(L("블리자드 파티 찾기 목록을 다시 받아요"), 1, 1, 1); GameTooltip:Show() end)
    pb.re:HookScript("OnLeave", function() GameTooltip:Hide() end)
    pb.s = Font(pb, 11, DIM); pb.s:SetPoint("RIGHT", pb.re, "LEFT", -8, 0); pb.s:SetJustifyH("RIGHT")
    pb.rows = {}
    pb:EnableMouseWheel(true)
    pb:SetScript("OnMouseWheel", function(_, d) pscroll = math.max(0, pscroll - d); Paint() end)
    -- C1: 파티찾기 채널에 안 들어가 있으면 금색 알림 띠
    pb.warn = CreateFrame("Frame", nil, pb); pb.warn:SetPoint("TOPLEFT", 8, -36); pb.warn:SetPoint("TOPRIGHT", -8, -36); pb.warn:SetHeight(62)
    Box(pb.warn, { 0.2, 0.14, 0.04 }, { 0.84, 0.65, 0.31 }, 1, 1)
    pb.warn.h = Font(pb.warn, 13, GOLD); pb.warn.h:SetPoint("TOPLEFT", 10, -7); pb.warn.h:SetText(L("파티찾기 채널에 안 들어가 있어요"))
    pb.warn.s = Font(pb.warn, 11, { 0.85, 0.8, 0.7 }); pb.warn.s:SetPoint("TOPLEFT", 10, -25); pb.warn.s:SetText(L("그래서 채널에 올라온 파티 글이 안 보여요 · 블리자드 목록만 보이는 중"))
    pb.warn.b1 = Btn(pb.warn, L("들어가기"), true, 76); pb.warn.b1:SetHeight(20); pb.warn.b1:SetPoint("BOTTOMLEFT", 10, 6)
    pb.warn.b2 = Btn(pb.warn, L("채팅창엔 숨기고 들어가기"), false, 160); pb.warn.b2:SetHeight(20); pb.warn.b2:SetPoint("LEFT", pb.warn.b1, "RIGHT", 6, 0)
    pb.warn.b3 = Btn(pb.warn, L("다시 안 보기"), false, 86); pb.warn.b3:SetHeight(20); pb.warn.b3:SetPoint("LEFT", pb.warn.b2, "RIGHT", 6, 0)
    pb.warn.b1:SetScript("OnClick", function() ChanJoinRef(false) end)
    pb.warn.b2:SetScript("OnClick", function() DB().chanHide = true; ChanJoinRef(true) end)
    pb.warn.b3:SetScript("OnClick", function() DB().chanNoNag = true; Paint() end)
    pb.warn:Hide()
    pb.clip = CreateFrame("Frame", nil, pb); pb.clip:SetPoint("TOPLEFT", 6, -36); pb.clip:SetPoint("BOTTOMRIGHT", -6, 8)
    pb.clip:SetClipsChildren(true)
    pb.colW = colW
    pb.empty = Font(pb, 12, DIM); pb.empty:SetPoint("TOP", 0, -60); pb.empty:SetJustifyH("CENTER"); pb.empty:SetWordWrap(true); pb.empty:SetWidth(colW - 40)
    pb.post = Btn(pb, L("내 파티 올리기"), true, 120); pb.post:SetPoint("TOP", pb.empty, "BOTTOM", 0, -10)
    pb.post:SetScript("OnClick", function() hero.find:Click() end)
    h.pb = pb
    -- 우두머리 · 나오는 템 칸
    local rc = CreateFrame("Frame", nil, h); rc:SetPoint("TOPLEFT", pb, "TOPRIGHT", 10, 0); rc:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -10, 10)
    h.rc = rc
    -- 퀘스트 화면 (파티 글 + 오른쪽 칸 자리를 다 써요 · DungeonQuest.lua 가 채워요)
    local qp = CreateFrame("Frame", nil, h); qp:SetPoint("TOPLEFT", pb, "TOPLEFT", 0, 0); qp:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -10, 10)
    Box(qp, { 0.085, 0.07, 0.055 }, { 0.24, 0.19, 0.12 }, 1, 1)
    qp.h = Font(qp, 13.5, GOLD); qp.h:SetPoint("TOPLEFT", 12, -10); qp.h:SetText(L("퀘스트"))
    qp.s = Font(qp, 11, DIM); qp.s:SetPoint("TOPRIGHT", -12, -12); qp.s:SetJustifyH("RIGHT")
    qp.foot = Font(qp, 11, DIM); qp.foot:SetPoint("BOTTOMLEFT", 12, 12); qp.foot:SetPoint("RIGHT", qp, "RIGHT", -130, 0)
    qp:Hide()
    h.qp = qp
    local bb = CreateFrame("Frame", nil, rc); bb:SetAllPoints()
    Box(bb, { 0.085, 0.07, 0.055 }, { 0.24, 0.19, 0.12 }, 1, 1)
    bb.h = Font(bb, 13.5, GOLD); bb.h:SetPoint("TOPLEFT", 12, -10); bb.h:SetText(L("우두머리 · 나오는 템"))
    -- 위 탭: 우두머리 · 템 / 퀘스트 (DungeonQuest.lua)
    bb.tl = Btn(bb, L("우두머리 · 템"), false, 92); bb.tl:SetHeight(20); bb.tl:SetPoint("TOPLEFT", 8, -7)
    bb.tq = Btn(bb, L("퀘스트"), false, 70); bb.tq:SetHeight(20); bb.tq:SetPoint("LEFT", bb.tl, "RIGHT", 4, 0)
    bb.tl:SetScript("OnClick", function() DB().rtab = "loot"; bscroll = 0; Paint() end)
    bb.tq:SetScript("OnClick", function() DB().rtab = "quest"; Paint() end)
    bb.tl:Hide(); bb.tq:Hide()   -- 퀘스트는 위 [퀘스트] 단추로 옮겼어요
    bb.s = Font(bb, 11, DIM); bb.s:SetPoint("TOPRIGHT", -12, -12); bb.s:SetJustifyH("RIGHT"); bb.s:SetText(L("★ = 내 BiS"))
    bb:EnableMouseWheel(true)
    bb:SetScript("OnMouseWheel", function(_, d) bscroll = math.max(0, bscroll - d * 3); Paint() end)
    bb.lines = {}
    local LH = 22
    for i = 1, 20 do
        local r = CreateFrame("Button", nil, bb); r:SetHeight(LH); r:SetPoint("TOPLEFT", 8, -32 - (i - 1) * LH); r:SetPoint("TOPRIGHT", -8, -32 - (i - 1) * LH)
        r.ic = r:CreateTexture(nil, "ARTWORK"); r.ic:SetSize(18, 18); r.ic:SetPoint("LEFT", 4, 0)
        r.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.t = Font(r, 12); r.t:SetPoint("LEFT", r.ic, "RIGHT", 6, 0); r.t:SetPoint("RIGHT", r, "RIGHT", -70, 0)
        r.b = Btn(r, L("선입"), false, 58); r.b:SetHeight(19); r.b:SetPoint("RIGHT", -2, 0)
        r:SetScript("OnEnter", function(self)
            if self.id then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); pcall(GameTooltip.SetItemByID, GameTooltip, self.id); GameTooltip:Show() end
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r:Hide()
        bb.lines[i] = r
    end
    -- 아래: 지금 파티 선입 + 알리기
    bb.foot = Font(bb, 11, DIM); bb.foot:SetPoint("BOTTOMLEFT", 12, 12); bb.foot:SetPoint("RIGHT", bb, "RIGHT", -110, 0)
    bb.say = Btn(bb, L("파티에 알리기"), false, 92); bb.say:SetPoint("BOTTOMRIGHT", -10, 8)
    bb.say:SetScript("OnClick", function() if ns.SunipAnnounce then ns.SunipAnnounce() end end)
    local fl = Tex(bb, "ARTWORK", { 0.2, 0.16, 0.11 }, 1); fl:SetPoint("BOTTOMLEFT", 8, 36); fl:SetPoint("BOTTOMRIGHT", -8, 36); fl:SetHeight(1)
    h.bb = bb
    local acc = 0
    h:SetScript("OnUpdate", function(_, el) acc = acc + el; if acc > 3 then acc = 0; if ns.LFGSearchNow then ns.LFGSearchNow() end; Paint() end end)
    h:SetScript("OnShow", function()
        wipe(bisCache); dscroll = 0
        -- 대화 · 모집 글 칸 (예전 파티 찾기 오른쪽 칸)을 오른쪽 칸에 붙여요
        if ns.LFGHostChat and not h.chatHosted then
            local M = ns.LFGHostChat(rc)
            if M then
                h.chatHosted = true
                M:HookScript("OnShow", function() bb:Hide() end)
                M:HookScript("OnHide", function() bb:Show() end)
            end
        end
    end)
end

-- 파티 글 한 줄: 구하는 자리 아이콘 · 파티원 점 · 내 BiS · 마우스 올리면 자세히 (예전 파티 찾기처럼)
local ROLE_ATLAS = { T = "roleicon-tiny-tank", H = "roleicon-tiny-healer", D = "roleicon-tiny-dps" }
local ROLE_COL = { T = { 0.56, 0.69, 0.91 }, H = { 0.53, 0.81, 0.61 }, D = { 0.91, 0.6, 0.55 } }
local ROLE_KO = { T = "탱", H = "힐", D = "딜" }
function PaintNeed(r, p, goals)
    -- 둘째 줄 (이름 줄 아래): 구함 / 구성 · 역할 아이콘 · 파티원 점 · 방식 · 내 BiS
    local x, Y = 6, -26
    local used = false
    for _, ro in ipairs(r.roles) do ro.ic:Hide(); ro.t:Hide() end
    for _, d in ipairs(r.dots) do d:Hide() end
    -- 구하는 자리: 채널 글 = 글에서 읽은 것 · 5인 블리자드 = 지금 구성에서 모자란 자리 · 공대 블리자드 = 지금 구성 (블리자드 창처럼)
    local need = (p.kind == "s") and p.offer or p.need
    local label
    local nn0 = p.e and tonumber(p.e.n) or 0
    local orN = p.kind == "b" and p.e and not p.e.needSaid and p.e.needOr
    if p.kind == "s" then label = nil
    elseif orN then label = (L("구함 %d자리")):format(orN)   -- 남은 자리가 적어서 「이 중에서」
    elseif type(need) == "table" and next(need) then label = L("구함") end
    -- 구함 = 주황 알약 (모자란 자리) · 구성 = 파랑 알약 (지금 있는 사람)
    if label then
        if not r.lab then
            r.labBg = r:CreateTexture(nil, "ARTWORK"); r.labBg:SetTexture(WHITE)
            r.lab = ns.Font(r, 10.5, TXT); r.lab:SetDrawLayer("OVERLAY")
        end
        local isNeed = label ~= L("구성")
        local c = isNeed and { 1, 0.62, 0.3 } or { 0.62, 0.78, 1 }
        r.lab:SetText(label); r.lab:SetTextColor(c[1], c[2], c[3])
        local w = (r.lab:GetStringWidth() or 20) + 10
        r.labBg:ClearAllPoints(); r.labBg:SetPoint("TOPLEFT", r, "TOPLEFT", x, Y + 1); r.labBg:SetSize(w, 16)
        r.labBg:SetVertexColor(c[1] * 0.3, c[2] * 0.3, c[3] * 0.3, 0.95)
        r.lab:ClearAllPoints(); r.lab:SetPoint("CENTER", r.labBg, "CENTER", 0, 0)
        r.lab:Show(); r.labBg:Show(); used = true
        x = x + w + 6
    elseif r.lab then r.lab:Hide(); r.labBg:Hide() end
    if type(need) == "table" then
        local i = 0
        for _, k in ipairs({ "T", "H", "D" }) do
            local v = need[k]
            if v and (v ~= 0 or label == L("구성")) then
                i = i + 1
                local ro = r.roles[i]
                local ok = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(ROLE_ATLAS[k]) and pcall(ro.ic.SetAtlas, ro.ic, ROLE_ATLAS[k])
                ro.ic:ClearAllPoints(); ro.ic:SetPoint("TOPLEFT", r, "TOPLEFT", x, Y); ro.ic:SetShown(ok and true or false); used = true
                local c = ROLE_COL[k]
                local txt = ok and ((type(v) == "number" and p.kind ~= "s" and not orN) and tostring(v) or "") or (L(ROLE_KO[k]) .. ((type(v) == "number" and (v > 1 or label == L("구성")) and p.kind ~= "s") and v or ""))
                ro.t:SetText(txt); ro.t:SetTextColor(c[1], c[2], c[3])
                ro.t:ClearAllPoints(); ro.t:SetPoint("LEFT", ro.ic, ok and "RIGHT" or "LEFT", ok and 1 or 0, 0); ro.t:Show()
                x = x + (ok and 15 or 0) + math.floor((ro.t:GetStringWidth() or 0) + 0.5) + 6
            end
        end
    end
    -- 블리자드 파티: 직업색 점 (5인 = 빈자리까지 다섯 개 · 공대 = 있는 사람만 열 개까지 + 나머지 수)
    local e = p.e
    if r.more then r.more:Hide() end
    if p.kind == "b" and e then
        local nn = tonumber(e.n) or 1
        x = x + 4
        local shown = nn <= 5 and 5 or math.min(nn, 10)
        for k = 1, shown do
            local d = r.dots[k]
            d:ClearAllPoints(); d:SetPoint("TOPLEFT", r, "TOPLEFT", x + (k - 1) * 12, Y - 3); used = true
            local c = e.members and e.members[k]
            if c then local cr, cg, cb = ClassRGB(c ~= "?" and c or nil); d:SetVertexColor(cr, cg, cb, 1) else d:SetVertexColor(0.25, 0.21, 0.18, 1) end
            d:Show()
        end
        x = x + shown * 12 + 2
        if nn > 10 and r.more then
            r.more:ClearAllPoints(); r.more:SetPoint("TOPLEFT", r, "TOPLEFT", x, Y - 1); r.more:SetText("+" .. (nn - 10)); r.more:Show()
            x = x + (r.more:GetStringWidth() or 16) + 4
        end
    end
    -- 방식 · 내 BiS
    local extra = {}
    if p.method then extra[#extra + 1] = L(p.method) end
    local items = p.post and p.post.items or {}
    local hit = false
    for _, id in ipairs(items) do if goals and goals[id] then hit = true end end
    if hit then extra[#extra + 1] = "|cfff29fb8★ " .. L("내 BiS") .. "|r" end
    r.need:ClearAllPoints(); r.need:SetPoint("TOPLEFT", r, "TOPLEFT", x + 2, Y - 1); r.need:SetPoint("RIGHT", r, "RIGHT", -70, 0)
    r.need:SetText(table.concat(extra, "  ")); r.need:SetTextColor(GOLD2[1], GOLD2[2], GOLD2[3])
    if #extra > 0 then used = true end
    r.line2 = used
    -- 오래된 채널 글은 흐리게 (3분)
    r:SetAlpha((p.kind == "c" and time() - (p.t or 0) > 180) and 0.6 or 1)
    -- 마우스 올리면: 글 전체 · 파티원 직업 · 메모 · 템
    r.tip = function(tt)
        tt:SetText(p.who or "?", ClassRGB(p.class))
        if p.text and p.text ~= "" then tt:AddLine(p.text, 1, 1, 1, true) end
        if e and e.members then
            -- 직업별 수 (공대 모집이면 "전사 3, 사제 2 …")
            local cnt, order = {}, {}
            for k = 1, 40 do
                local c = e.members[k]
                if c and c ~= "?" then
                    if not cnt[c] then cnt[c] = 0; order[#order + 1] = c end
                    cnt[c] = cnt[c] + 1
                end
            end
            local cls = {}
            for _, c in ipairs(order) do
                local lc = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c]
                local nm = type(lc) == "string" and lc or c
                cls[#cls + 1] = cnt[c] > 1 and (nm .. " " .. cnt[c]) or nm
            end
            local nn = tonumber(e.n) or #cls
            if #cls > 0 then tt:AddLine(L("파티") .. " " .. (nn > 5 and (L("%d명")):format(nn) or (nn .. "/5")) .. "  " .. table.concat(cls, ", "), 0.75, 0.75, 0.75, true) end
        end
        if #items > 0 then
            local names = {}
            for _, id in ipairs(items) do
                local n, _, q = GetItemInfo(id)
                local col = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
                names[#names + 1] = (col and col.hex or "|cffffffff") .. "[" .. (n or "…") .. "]|r" .. ((goals and goals[id]) and " |cfff29fb8★|r" or "")
            end
            tt:AddLine(table.concat(names, " "), 1, 1, 1, true)
        end
    end
end

-- 파티 글 줄 (필요할 때 만들어요) · 글은 두 줄까지 · 단추는 오른쪽에 세로로
local function PRow(i)
    local pb = S.home.pb
    local r = pb.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, pb.clip)
    r:SetWidth(pb.colW - 12)
    r.line = Tex(r, "ARTWORK", { 0.24, 0.19, 0.12 }, 1); r.line:SetPoint("BOTTOMLEFT", 2, 0); r.line:SetPoint("BOTTOMRIGHT", -2, 0); r.line:SetHeight(1)
    r.who = Font(r, 13); r.who:SetPoint("TOPLEFT", 6, -7)
    r.tag = Font(r, 10.5, DIM); r.tag:SetPoint("LEFT", r.who, "RIGHT", 7, 0)
    r.roles = {}
    for k = 1, 3 do
        local ic = r:CreateTexture(nil, "ARTWORK"); ic:SetSize(14, 14)
        r.roles[k] = { ic = ic, t = ns.Font(r, 11, TXT) }
    end
    r.dots = {}
    for k = 1, 10 do
        local d = r:CreateTexture(nil, "ARTWORK"); d:SetTexture((ns.MEDIA or "Interface\\AddOns\\LeelUI\\media\\") .. "circle"); d:SetSize(9, 9)
        r.dots[k] = d
    end
    r.more = Font(r, 10.5, DIM)
    r.need = Font(r, 11, GOLD2)
    r.hl = Tex(r, "BACKGROUND", { 1, 1, 1 }, 0); r.hl:SetAllPoints()
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
        self.hl:SetVertexColor(1, 1, 1, 0.04)
        -- 툴팁은 마우스 옆에 (마우스를 따라다녀요)
        if self.tip then
            if not pcall(GameTooltip.SetOwner, GameTooltip, self, "ANCHOR_CURSOR_RIGHT", 18, -10) then GameTooltip:SetOwner(self, "ANCHOR_CURSOR") end
            self.tip(GameTooltip); GameTooltip:Show()
        end
    end)
    r:SetScript("OnLeave", function(self) self.hl:SetVertexColor(1, 1, 1, 0); GameTooltip:Hide() end)
    r.text = ns.Font(r, 12, { 0.9, 0.88, 0.84 }); r.text:SetJustifyH("LEFT"); r.text:SetJustifyV("TOP")
    r.text:SetWordWrap(true); if r.text.SetMaxLines then r.text:SetMaxLines(2) end
    if r.text.SetSpacing then r.text:SetSpacing(2) end
    r.text:SetPoint("TOPLEFT", 6, -28); r.text:SetWidth(pb.colW - 12 - 12 - 70)
    r.ap = Btn(r, L("신청"), true, 58); r.ap:SetPoint("TOPRIGHT", -4, -7)
    r.wh = Btn(r, L("귓말"), false, 58)
    pb.rows[i] = r
    return r
end


----------------------------------------------------------------------
-- 머리 칸 작은 지역 지도 (E1): 입구 핀 · 내 위치 화살표 · 거리 · 방향
----------------------------------------------------------------------
local DIR8 = { "북", "북동", "동", "남동", "남", "남서", "서", "북서" }
local function ContinentName(m)
    for _ = 1, 6 do
        local info = m and C_Map.GetMapInfo(m)
        if not info then return nil end
        if info.mapType == (Enum.UIMapType and Enum.UIMapType.Continent or 2) then return info.name end
        m = info.parentMapID
    end
end
local function WorldPos(m, x, y)
    if not (C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, m, CreateVector2D(x, y))
    if ok and cont and pos then return cont, pos end
end
local ent = {}   -- 지금 보여 주는 입구 { m, x, y }
function MiniMap(key, lv)
    ent.lv = lv
    local mm = S.home.hero.mm
    local m, x, y
    if key and ns.BiSEntrance then m, x, y = ns.BiSEntrance(key) end
    ent.m, ent.x, ent.y = m, x and x / 100, y and y / 100
    if not m then
        mm.c:Hide(); mm.zText = L("입구 자료가 없어요"); mm.dText = nil; ent.zn = nil; mm.cap:SetText(L("입구 자료가 없어요"))
        return
    end
    mm.c:Show()
    -- 지역 지도 그림 (조각들)
    if mm.mapID ~= m then
        mm.mapID = m
        for _, t in ipairs(mm.tiles) do t:Hide() end
        local okL, layers = pcall(C_Map.GetMapArtLayers, m)
        local okT, files = pcall(C_Map.GetMapArtLayerTextures, m, 1)
        local l = okL and layers and layers[1]
        if l and okT and files then
            local cols = math.ceil(l.layerWidth / l.tileWidth)
            local sc = MAP_W / l.layerWidth
            mm.c:SetSize(MAP_W, l.layerHeight * sc)
            for i, fid in ipairs(files) do
                local t = mm.tiles[i]
                if not t then t = mm.c:CreateTexture(nil, "BACKGROUND", nil, 1); mm.tiles[i] = t end
                local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
                t:SetTexture(fid); t:SetSize(l.tileWidth * sc, l.tileHeight * sc)
                t:ClearAllPoints(); t:SetPoint("TOPLEFT", mm.c, "TOPLEFT", col * l.tileWidth * sc, -row * l.tileHeight * sc)
                t:Show()
            end
            -- 가 본 곳 밝히기 (세계 지도처럼 탐험한 지역 그림을 위에 덮어요)
            mm.ovl = mm.ovl or {}
            for _, t in ipairs(mm.ovl) do t:Hide() end
            local okE, ex = pcall(C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures or function() end, m)
            local n = 0
            if okE and type(ex) == "table" then
                for _, info in ipairs(ex) do
                    local nw, nh = info.numTexturesWide or 1, info.numTexturesTall or 1
                    local tw, th = info.textureWidth or 0, info.textureHeight or 0
                    for j = 1, nh do
                        local ph = (j < nh) and 256 or (th - 256 * (nh - 1))
                        local fh = (j < nh) and 256 or 16
                        if j == nh then while fh < ph do fh = fh * 2 end end
                        for k = 1, nw do
                            local pw = (k < nw) and 256 or (tw - 256 * (nw - 1))
                            local fw = (k < nw) and 256 or 16
                            if k == nw then while fw < pw do fw = fw * 2 end end
                            local fid = info.fileDataIDs and info.fileDataIDs[(j - 1) * nw + k]
                            if fid and pw > 0 and ph > 0 then
                                n = n + 1
                                local t = mm.ovl[n]
                                if not t then t = mm.c:CreateTexture(nil, "BACKGROUND", nil, 3); mm.ovl[n] = t end
                                t:SetTexture(fid)
                                t:SetTexCoord(0, pw / fw, 0, ph / fh)
                                t:SetSize(pw * sc, ph * sc)
                                t:ClearAllPoints(); t:SetPoint("TOPLEFT", mm.c, "TOPLEFT", ((info.offsetX or 0) + 256 * (k - 1)) * sc, -((info.offsetY or 0) + 256 * (j - 1)) * sc)
                                t:Show()
                            end
                        end
                    end
                end
            end
        else
            mm.c:SetSize(MAP_W, MAP_W * 2 / 3)
        end
    end
    local info = C_Map.GetMapInfo(m)
    local zn = info and info.name or "?"
    ent.zn = zn
    local W, H = mm.c:GetWidth(), mm.c:GetHeight()
    local vw, vh = BADGE_W, BADGE_H
    local cx, cy = (ent.x or 0.5) * W, (ent.y or 0.5) * H
    local ox = math.max(vw - W, math.min(0, vw / 2 - cx))
    local oy = math.max(vh - H, math.min(0, vh / 2 - cy))
    mm.c:ClearAllPoints(); mm.c:SetPoint("TOPLEFT", mm, "TOPLEFT", ox, -oy)
    if ent.x then
        for _, t in ipairs({ mm.pin, mm.pinRim, mm.glow }) do t:ClearAllPoints(); t:SetPoint("CENTER", mm.c, "TOPLEFT", cx, -cy); t:Show() end
        mm.lvl:ClearAllPoints(); mm.lvl:SetPoint("LEFT", mm.pin, "RIGHT", 2, 0); mm.lvl:SetText(ent.lv or ""); mm.lvl:Show()
        mm.zText = zn .. "  ·  " .. (L("입구 %.1f, %.1f")):format(ent.x * 100, ent.y * 100)
    else
        mm.pin:Hide(); mm.pinRim:Hide(); mm.glow:Hide(); mm.lvl:Hide()
        mm.zText = zn .. "  ·  " .. L("입구 자리는 몰라요")
    end
    MiniMe()
end
function MiniMe()
    if not (S and S.home and S.home:IsVisible()) then return end
    local mm = S.home.hero.mm
    mm.me:Hide(); if mm.line then mm.line:Hide() end
    if not ent.m then return end
    local inInst = IsInInstance()
    if inInst then mm.cap:SetText(L("지금 던전 안이에요")); mm.dText = nil; return end
    if not ent.x then
        local cn = ContinentName(ent.m)
        mm.cap:SetText(cn or ""); mm.dText = nil; return
    end
    -- 내 위치 (같은 지역 지도 위에 있으면 화살표)
    local W, H = mm.c:GetWidth(), mm.c:GetHeight()
    local okP, pos = pcall(C_Map.GetPlayerMapPosition, ent.m, "player")
    local px, py = okP and pos and pos.x, okP and pos and pos.y
    if px and py and px > 0 and px < 1 and py > 0 and py < 1 then
        mm.me:ClearAllPoints(); mm.me:SetPoint("CENTER", mm.c, "TOPLEFT", px * W, -py * H)
        local f = GetPlayerFacing and GetPlayerFacing()
        if f then mm.me:SetRotation(f) end
        mm.me:Show()
        if mm.line then
            mm.line:SetStartPoint("TOPLEFT", mm.c, px * W, -py * H)
            mm.line:SetEndPoint("TOPLEFT", mm.c, ent.x * W, -ent.y * H)
            mm.line:Show()
        end
    end
    -- 거리 · 방향 (같은 대륙일 때만)
    local bm = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local okB, bpos = pcall(C_Map.GetPlayerMapPosition, bm or 0, "player")
    local c1, w1 = nil, nil
    if okB and bpos then c1, w1 = WorldPos(bm, bpos.x, bpos.y) end
    local c2, w2 = WorldPos(ent.m, ent.x, ent.y)
    if c1 and c2 and c1 == c2 then
        local dn, dw = w2.x - w1.x, w2.y - w1.y
        local yd = math.sqrt(dn * dn + dw * dw)
        local ang = math.atan2(-dw, dn)   -- 북 = 0 · 동 = +
        local i = math.floor(((ang / (2 * math.pi)) * 8 + 0.5)) % 8 + 1
        local mtr = yd * 0.9144
        local dist = mtr >= 1000 and (L("%.1fkm")):format(mtr / 1000) or (L("%dm")):format(math.floor(mtr / 10 + 0.5) * 10)
        mm.dText = (L("여기서 약 %s · %s쪽")):format(dist, L(DIR8[i]))
        mm.cap:SetText(L("입구") .. " · " .. dist .. " " .. L(DIR8[i]))
    else
        local cn = ContinentName(ent.m)
        mm.dText = cn and ((L("다른 대륙 · %s")):format(cn)) or nil
        mm.cap:SetText(cn or "")
    end
end

----------------------------------------------------------------------
-- [선입] → 파티원 고르기 (혼자면 바로 내 선입)
----------------------------------------------------------------------
local CM
function ClaimMenu(owner, id, dkey)
    local mem = ns.SunipMembers and ns.SunipMembers() or {}
    -- 혼자여도 목록을 띄워요 (나 + 「파티에 들어가면 파티원도 골라요」)
    if not CM then
        CM = CreateFrame("Frame", "LeelUI_DungeonClaimMenu", UIParent)
        CM:SetFrameStrata("TOOLTIP"); CM:SetClampedToScreen(true); CM:EnableMouse(true)
        Box(CM, { 0.08, 0.065, 0.05 }, GOLD2, 1, 0.98)
        CM.h = Font(CM, 11.5, GOLD); CM.h:SetPoint("TOPLEFT", 10, -8); CM.h:SetText(L("누구 선입?"))
        CM.rows = {}
        CM:SetScript("OnUpdate", function(self)
            -- 밖을 누르면 닫혀요
            if IsMouseButtonDown("LeftButton") and not self:IsMouseOver() and not (self.owner and self.owner:IsMouseOver()) then self:Hide() end
        end)
        tinsert(UISpecialFrames, "LeelUI_DungeonClaimMenu")
    end
    local owners = {}
    for _, c in ipairs(ns.SunipClaimList and ns.SunipClaimList() or {}) do owners[c.who] = c.id end
    local cur = nil
    for who, cid in pairs(owners) do if cid == id then cur = who end end
    local list = {}
    for _, m in ipairs(mem) do list[#list + 1] = { who = m.key, class = m.class } end
    if cur then list[#list + 1] = { clear = true } end
    if #mem <= 1 then list[#list + 1] = { hint = true } end
    for _, r in ipairs(CM.rows) do r:Hide() end
    local y = -26
    for i, e in ipairs(list) do
        local r = CM.rows[i]
        if not r then
            r = CreateFrame("Button", nil, CM); r:SetHeight(22)
            r.hl = Tex(r, "BACKGROUND", GOLD, 0); r.hl:SetAllPoints()
            r.t = Font(r, 12); r.t:SetPoint("LEFT", 10, 0)
            r.s = Font(r, 10.5, DIM); r.s:SetPoint("RIGHT", -8, 0); r.s:SetJustifyH("RIGHT")
            r:SetScript("OnEnter", function(self) self.hl:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.12) end)
            r:SetScript("OnLeave", function(self) self.hl:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0) end)
            CM.rows[i] = r
        end
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 2, y); r:SetPoint("TOPRIGHT", -2, y)
        r:Enable()
        if e.hint then
            r.t:SetText(L("파티에 들어가면 파티원도 골라요")); r.t:SetTextColor(DIM[1], DIM[2], DIM[3]); r.s:SetText(""); r:Disable()
        elseif e.clear then
            r.t:SetText(L("선입 빼기")); r.t:SetTextColor(1, 0.45, 0.4); r.s:SetText("")
        else
            r.t:SetText(e.who); r.t:SetTextColor(ClassRGB(e.class))
            local has = owners[e.who]
            if e.who == cur then r.s:SetText(L("지금 이 템")); r.s:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
            elseif has then r.s:SetText(L("다른 템 선입 중")); r.s:SetTextColor(DIM[1], DIM[2], DIM[3])
            else r.s:SetText("") end
        end
        r:SetScript("OnClick", function()
            if ns.SunipClaimFor then ns.SunipClaimFor(not e.clear and e.who or nil, id, dkey) end
            CM:Hide(); Paint()
        end)
        r:Show()
        y = y - 22
    end
    CM:SetSize(#mem <= 1 and 230 or 190, -y + 6)
    CM.owner = owner
    CM:ClearAllPoints(); CM:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", 0, -2)
    CM:Show()
end

local function DRow(i)
    local h = S.home
    local r = h.drows[i]
    if r then return r end
    r = CreateFrame("Button", nil, h.left); r:SetHeight(ROW_H)
    -- 던전 그림 띠 (왼쪽은 어둡게 · 글씨가 잘 보이게)
    r.art = r:CreateTexture(nil, "BACKGROUND", nil, 0); r.art:SetPoint("TOPLEFT", 0, -1); r.art:SetPoint("BOTTOMRIGHT", 0, 1)
    r.shade = r:CreateTexture(nil, "BACKGROUND", nil, 1); r.shade:SetTexture(WHITE); r.shade:SetAllPoints()
    if not (r.shade.SetGradient and CreateColor and pcall(r.shade.SetGradient, r.shade, "HORIZONTAL", CreateColor(0.05, 0.04, 0.03, 0.92), CreateColor(0.05, 0.04, 0.03, 0.35))) then r.shade:SetVertexColor(0.05, 0.04, 0.03, 0.7) end
    r.sep = Tex(r, "BORDER", { 0, 0, 0 }, 0.8); r.sep:SetPoint("BOTTOMLEFT"); r.sep:SetPoint("BOTTOMRIGHT"); r.sep:SetHeight(1)
    r.sel = r:CreateTexture(nil, "BACKGROUND", nil, 2); r.sel:SetTexture(WHITE); r.sel:SetAllPoints(); r.sel:SetVertexColor(1, 1, 1, 0)
    r.bar = Tex(r, "ARTWORK", GOLD, 0); r.bar:SetPoint("TOPLEFT"); r.bar:SetPoint("BOTTOMLEFT"); r.bar:SetWidth(3)
    r.n = Font(r, 13, GOLD); r.n:SetPoint("TOPLEFT", 12, -6); r.n:SetPoint("RIGHT", r, "RIGHT", -50, 0)
    r.lv = Font(r, 11, GOLD2); r.lv:SetPoint("TOPRIGHT", -10, -7); r.lv:SetJustifyH("RIGHT")
    r.p1 = Pill(r); r.p1:SetPoint("TOPLEFT", 12, -24)
    r.none = Font(r, 10.5, { 0.55, 0.5, 0.42 }); r.none:SetPoint("TOPLEFT", 12, -26); r.none:SetText(L("파티 글 없음"))
    r.p2 = Pill(r); r.p2:SetPoint("LEFT", r.p1, "RIGHT", 4, 0)
    r:SetScript("OnClick", function(self)
        if selKey ~= self.key and ns.LFGPreClear then ns.LFGPreClear() end
        selKey = self.key; bscroll = 0; pscroll = 0
        if ns.LFGSelect then ns.LFGSelect(self.key) end
        Paint()
    end)
    r:SetScript("OnEnter", function(self) if selKey ~= self.key then self.sel:SetVertexColor(1, 1, 1, 0.04) end end)
    r:SetScript("OnLeave", function(self) if selKey ~= self.key then self.sel:SetVertexColor(1, 1, 1, 0) end end)
    h.drows[i] = r
    return r
end
local function Head(i, text)
    local h = S.home
    h.dheads = h.dheads or {}
    local t = h.dheads[i]
    if not t then t = Font(h.left, 11, { 0.62, 0.54, 0.35 }); h.dheads[i] = t end
    t:SetText(text); t:Show()
    return t
end

function Paint()
    if not (S and S.home and S.home:IsShown()) then return end
    local h = S.home
    -- 던전 안(공격대 안)이면 그 쪽 탭으로
    if not selKey then
        local cur = _G.LeelMap_CurrentDungeonKey and _G.LeelMap_CurrentDungeonKey()
        if cur then DB().tab = RX.Is(cur) and "raid" or "dungeon" end
    end
    local tab = RX.Tab()
    local isR = tab == "raid"
    for _, b in ipairs(h.tabs) do
        local on = b.mode == tab
        b:SetFill(on and { 0.22, 0.17, 0.06 } or { 0.08, 0.065, 0.05 }, 1); b:SetEdge(on and GOLD2 or { 0.36, 0.29, 0.18 }, 1)
        b.t:SetTextColor(unpack(on and GOLD or DIM))
    end
    h.sb.ph:SetText(isR and L("공격대 검색 (초성도 돼요)") or L("던전 검색 (초성도 돼요)"))
    local fit, rest
    if isR then fit, rest = RX.Raids() else fit, rest = Dungeons() end
    -- 고른 곳이 다른 탭 것이면 이 탭 맨 위로
    if selKey and RX.Is(selKey) ~= isR then selKey = nil end
    local q = h.q or ""
    if q ~= "" and ns.LFGDungeonMatch then
        local function F2(list) local o = {}; for _, d in ipairs(list) do if ns.LFGDungeonMatch(d.key, q) then o[#o + 1] = d end end; return o end
        fit, rest = F2(fit), F2(rest)
    end
    local g = ns.BiSGoalInfo and select(1, ns.BiSGoalInfo()) or {}
    if not selKey then
        selKey = _G.LeelMap_CurrentDungeonKey and _G.LeelMap_CurrentDungeonKey() or (fit[1] and fit[1].key) or (rest[1] and rest[1].key)
    end
    -- 왼쪽 목록 (머리 줄 + 던전 줄 · 굴리기)
    local items = {}
    if #fit > 0 then items[#items + 1] = { head = isR and L("공격대") or (L("내 레벨 %d · 갈 만한 던전")):format(UnitLevel("player") or 60) } end
    -- 수를 먼저 세고 · 고른 정렬대로
    local cnt = {}
    for _, list in ipairs({ fit, rest }) do
        for _, d in ipairs(list) do
            cnt[d.key] = { np = PostCount(d.key), nb = BisCount(d.key, g) }
        end
    end
    local mode = DB().sort or "lv"
    for _, b in ipairs(h.sorts) do
        local on = b.mode == mode
        b:SetFill(on and { 0.22, 0.17, 0.06 } or { 0.08, 0.065, 0.05 }, 1); b:SetEdge(on and GOLD2 or { 0.36, 0.29, 0.18 }, 1)
        b.t:SetTextColor(unpack(on and GOLD or DIM))
    end
    local function Sorted(list)
        local o = {}
        for _, d in ipairs(list) do o[#o + 1] = d end
        table.sort(o, function(a, b)
            local ca, cb = cnt[a.key], cnt[b.key]
            if mode == "party" and ca.np ~= cb.np then return ca.np > cb.np end
            if mode == "bis" and ca.nb ~= cb.nb then return ca.nb > cb.nb end
            if mode == "name" then return tostring(a.name) < tostring(b.name) end
            if a.ord and b.ord then return a.ord < b.ord end
            if a.lo ~= b.lo then return a.lo < b.lo end
            if a.hi ~= b.hi then return a.hi < b.hi end
            return tostring(a.name) < tostring(b.name)
        end)
        return o
    end
    fit, rest = Sorted(fit), Sorted(rest)
    local function Add(d)
        local c = cnt[d.key]
        items[#items + 1] = { d = d, np = c.np, nb = c.nb, hh = ROW_H }
    end
    for _, d in ipairs(fit) do Add(d) end
    if #rest > 0 then items[#items + 1] = { head = isR and L("예전 공격대 (모집 글이 있을 때만)") or L("다른 던전") } end
    for _, d in ipairs(rest) do Add(d) end
    if #items == 0 and q ~= "" then items[1] = { head = L("찾는 던전이 없어요") } end
    local avail = (HOME_H - 100)
    local maxStart = 1
    do -- 끝까지 굴렸을 때 첫 줄
        local hsum, k = 0, #items
        while k >= 1 do
            hsum = hsum + (items[k].head and 24 or items[k].hh)
            if hsum > avail then break end
            k = k - 1
        end
        maxStart = math.max(1, k + 1)
    end
    dscroll = math.min(dscroll, maxStart - 1)
    for _, r in ipairs(h.drows) do r:Hide() end
    for _, t in ipairs(h.dheads or {}) do t:Hide() end
    local y, ri, hi = -92, 0, 0
    for idx = 1 + dscroll, #items do
        local it = items[idx]
        local hh = it.head and 24 or it.hh
        if -y - 92 + hh > avail then break end
        if it.head then
            hi = hi + 1
            local t = Head(hi, it.head); t:ClearAllPoints(); t:SetPoint("TOPLEFT", h.left, "TOPLEFT", 12, y - 8)
        else
            ri = ri + 1
            local r = DRow(ri)
            local d = it.d
            r.key = d.key
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", h.left, "TOPLEFT", 1, y); r:SetPoint("TOPRIGHT", h.left, "TOPRIGHT", -1, y)
            r.n:SetText(d.name); r.lv:SetText(d.raid and (L("%d인")):format(RX.Size(d.key)) or (d.lo == d.hi and tostring(d.hi) or (d.lo .. "~" .. d.hi)))
            local art, _, aspect = nil, nil, nil
            if ns.BiSDungeonArt then art, _, aspect = ns.BiSDungeonArt(d.key) end
            if art then
                r.art:SetTexture(art); r.art:SetVertexColor(1, 1, 1, 1)
                local R = (LW - 2) / (ROW_H - 2)
                aspect = aspect or 4 / 3
                if aspect < R then local f = aspect / R; local c = 0.45; r.art:SetTexCoord(0, 1, math.max(0, c - f / 2), math.min(1, c + f / 2))
                else local f = R / aspect; r.art:SetTexCoord((1 - f) / 2, (1 + f) / 2, 0, 1) end
                r.art:Show()
            else r.art:Hide() end
            local on = selKey == d.key
            r.sel:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], on and 0.13 or 0)
            r.bar:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], on and 1 or 0)
            local np, nb = it.np, it.nb
            r:SetHeight(hh)
            r.p1:Hide(); r.p2:Hide()
            local first
            if np > 0 then r.p1:Set((d.raid and L("모집 %d") or L("파티 %d")):format(np), BLUE); r.p1:Show(); first = r.p1 end
            if nb > 0 then
                local p = first and r.p2 or r.p1
                p:Set((L("BiS %d")):format(nb), PINK); p:Show()
            end
            r.none:SetShown(np == 0 and nb == 0)
            r:Show()
        end
        y = y - hh
    end
    -- 오른쪽
    local key = selKey
    local name, lo, hi2 = key or "?", 0, 60
    for _, d in ipairs(fit) do if d.key == key then name, lo, hi2 = d.name, d.lo, d.hi end end
    for _, d in ipairs(rest) do if d.key == key then name, lo, hi2 = d.name, d.lo, d.hi end end
    local bosses = key and ns.BiSSunipBosses and ns.BiSSunipBosses(key) or {}
    local nb = key and BisCount(key, g) or 0
    local hero = h.hero
    hero.name:SetText(name)
    local nBoss = 0
    for _, b in ipairs(bosses) do if b.st > 0 then nBoss = nBoss + 1 end end

    MiniMap(key, lo == hi2 and tostring(hi2) or (lo .. "-" .. hi2))
    local chips = { { isR and (L("%d인")):format(RX.Size(key)) or (lo == hi2 and tostring(hi2) or (lo .. "~" .. hi2)) }, { (L("우두머리 %d")):format(nBoss) } }
    if ent.zn then chips[#chips + 1] = { ent.zn } end
    if nb > 0 then chips[#chips + 1] = { (L("내 BiS %d")):format(nb), { 0.97, 0.72, 0.8 }, PINK } end
    local npp = key and PostCount(key) or 0
    if npp > 0 then chips[#chips + 1] = { (isR and L("모집 %d") or L("파티 %d")):format(npp), { 0.74, 0.82, 1 }, BLUE } end
    hero.SetChips(chips)
    -- 배너 그림: 칸 비율에 맞게 가운데 띠만
    local art, _, aspect
    if key and ns.BiSDungeonArt then art, _, aspect = ns.BiSDungeonArt(key) end
    if art then
        hero.art:SetTexture(art); hero.art:SetVertexColor(1, 1, 1, 1); hero.art:Show()
        local R = (hero:GetWidth() or 860) / HERO_H
        aspect = aspect or 4 / 3
        if aspect < R then local f = aspect / R; local c = 0.45; hero.art:SetTexCoord(0, 1, math.max(0, c - f / 2), math.min(1, c + f / 2))
        else local f = R / aspect; hero.art:SetTexCoord((1 - f) / 2, (1 + f) / 2, 0, 1) end
    else hero.art:Hide() end
    -- 파티 글
    local pb = h.pb
    local posts = key and ns.LFGPostsFor and ns.LFGPostsFor(key) or {}
    -- 같은 사람이 채널 글 + 블리자드 파티를 둘 다 올렸으면 한 줄로 (블리자드 줄에 채널 글을 붙여요)
    do
        local bOf = {}
        for _, p in ipairs(posts) do if p.kind == "b" and p.who then bOf[p.who] = p end end
        local o = {}
        for _, p in ipairs(posts) do
            if p.kind == "c" and p.who and bOf[p.who] then
                local b = bOf[p.who]
                b.chan = p; b.post = p.post or b.post
                if (p.t or 0) > (b.t or 0) then b.t = p.t end
            else
                o[#o + 1] = p
            end
        end
        posts = o
    end
    -- 파티 글 먼저 · 혼자 찾는 사람은 아래
    do
        local g1, g2 = {}, {}
        for _, p in ipairs(posts) do if p.kind == "s" then g2[#g2 + 1] = p else g1[#g1 + 1] = p end end
        for _, p in ipairs(g2) do g1[#g1 + 1] = p end
        posts = g1
    end
    local nc, nbz = 0, 0
    local nso = 0
    for _, p in ipairs(posts) do if p.kind == "c" then nc = nc + 1 elseif p.kind == "s" then nso = nso + 1 else nbz = nbz + 1 end end
    pb.s:SetText((L("채널 %d · 블리자드 %d")):format(nc, nbz) .. (nso > 0 and ("  ·  " .. (L("혼자 %d")):format(nso)) or ""))
    -- C1 알림: 채널에 안 들어가 있으면 팝업 (접속마다 한 번 · 다시 안 보기를 안 눌렀을 때)
    pb.warn:Hide()
    pb.h:SetText(isR and L("공격대 모집 글") or L("파티 글"))
    local nag = not DB().chanNoNag and ns.LFGChannelId and not ns.LFGChannelId()
    if nag and not S.chanAsked then S.chanAsked = true; ChanPopup() end
    for _, r in ipairs(pb.rows) do r:Hide() end
    local avail = (pb.clip:GetHeight() or 400)
    pscroll = math.max(0, math.min(pscroll, #posts - 1))
    local y = 0
    for i = 1 + pscroll, #posts do
        local p = posts[i]
        local r = PRow(i - pscroll)
        r.who:SetText(p.who or "?"); r.who:SetTextColor(ClassRGB(p.class))
        local m = math.floor((time() - (p.t or time())) / 60)
        local when = m < 1 and L("방금") or (L("%d분")):format(m)
        if p.kind == "b" then
            local nn = tonumber(p.n)
            r.tag:SetText(L("블리자드") .. (p.chan and (" + " .. L("채널")) or "") .. " · " .. when .. (nn and ("  ·  " .. L("파티") .. " " .. (nn > 5 and (L("%d명")):format(nn) or (nn .. "/5"))) or ""))
            r.tag:SetTextColor(BLUE[1], BLUE[2], BLUE[3])
        elseif p.kind == "s" then
            r.tag:SetText(L("혼자") .. (p.lv and (" · Lv " .. p.lv) or "") .. " · " .. when); r.tag:SetTextColor(DIM[1], DIM[2], DIM[3])
        else
            r.tag:SetText(L("채널") .. " · " .. when); r.tag:SetTextColor(ORANGE[1], ORANGE[2], ORANGE[3])
        end
        PaintNeed(r, p, g)
        local top = r.line2 and 46 or 28
        -- 공격대: 인원 막대 · n/max · 출발 시간
        if not r.rbar then
            r.rbar = Tex(r, "ARTWORK", { 0.17, 0.13, 0.09 }, 1); r.rbar:SetSize(150, 7)
            r.rseg = {}
            for k = 1, 3 do r.rseg[k] = Tex(r, "OVERLAY", { 1, 1, 1 }, 1); r.rseg[k]:SetHeight(7) end
            r.rcnt = Font(r, 11, TXT)
            r.rwhen = Font(r, 11, GOLD)
            r.sun = ns.Font(r, 11, DIM); r.sun:SetJustifyH("LEFT"); r.sun:SetWordWrap(true)
            if r.sun.SetMaxLines then r.sun:SetMaxLines(2) end
        end
        r.rbar:Hide(); r.rcnt:Hide(); r.rwhen:Hide(); r.sun:Hide()
        for k = 1, 3 do r.rseg[k]:Hide() end
        local sunL
        if isR then
            local txt = (p.text or "") .. " " .. ((p.chan and p.chan.text) or "")
            local n, mx
            if p.kind == "b" then n, mx = tonumber(p.n), tonumber(p.max) or (p.e and tonumber(p.e.size)) end
            if not n then n, mx = RX.Count(txt) end
            mx = mx or (n and RX.Size(key))
            local when = RX.When(txt)
            if n or when then
                local x = 6
                if n then
                    r.rcnt:SetText(n .. "/" .. mx); r.rcnt:ClearAllPoints(); r.rcnt:SetPoint("TOPLEFT", r, "TOPLEFT", x, -top - 1); r.rcnt:Show()
                    x = x + (r.rcnt:GetStringWidth() or 30) + 6
                    r.rbar:ClearAllPoints(); r.rbar:SetPoint("TOPLEFT", r, "TOPLEFT", x, -top - 4); r.rbar:Show()
                    -- 블리자드 = 역할별 (탱 · 힐 · 딜) · 채널 = 한 색
                    local parts
                    local ro = p.kind == "b" and p.e and p.e.roles
                    if type(ro) == "table" and ((ro.T or 0) + (ro.H or 0) + (ro.D or 0)) > 0 then
                        parts = { { ro.T or 0, ROLE_COL.T }, { ro.H or 0, ROLE_COL.H }, { ro.D or 0, ROLE_COL.D } }
                    else parts = { { n, GOLD2 } } end
                    local px = 0
                    for k, e in ipairs(parts) do
                        local w = math.floor(150 * math.min(1, e[1] / mx) + 0.5)
                        if w > 0 and px + w <= 150 then
                            local sg = r.rseg[k]
                            sg:SetVertexColor(e[2][1], e[2][2], e[2][3], 1); sg:SetWidth(w)
                            sg:ClearAllPoints(); sg:SetPoint("TOPLEFT", r.rbar, "TOPLEFT", px, 0); sg:Show()
                            px = px + w
                        end
                    end
                    x = x + 158
                end
                if when then r.rwhen:SetText(when); r.rwhen:ClearAllPoints(); r.rwhen:SetPoint("TOPLEFT", r, "TOPLEFT", x, -top - 1); r.rwhen:Show() end
                top = top + 18
            end
            -- 글에 적힌 선입 → 이 공격대 템 이름으로 (내 BiS 는 분홍 ★)
            local list = RX.Sunip(key, txt)
            if list then
                local parts = {}
                for _, e in ipairs(list) do
                    local id = e.id or e.guess
                    local nm = id and ItemName(id) or e.abbr
                    if id and g and g[id] then parts[#parts + 1] = "|cfff29fb8" .. nm .. " ★|r"
                    elseif id then parts[#parts + 1] = "|cffe6dcc6" .. nm .. "|r" end
                end
                -- 이 공격대 템으로 찾은 것만 (「선입 있음」 같은 말은 빼요)
                if #parts > 0 then sunL = "|cffb8a888" .. L("글에 적힌 선입") .. "|r  " .. table.concat(parts, "  ·  ") end
            end
        end
        r.text:ClearAllPoints(); r.text:SetPoint("TOPLEFT", 6, -top)
        -- 내가 혼자 올린 등록: 단추 없이 「내 등록」
        local mine = false
        if p.kind == "s" and type(p.who) == "string" and ns.db and ns.db.lfgb and ns.db.lfgb.solo then
            -- 이 게임판은 이름 뒤에 성이 붙어요 (「슈엘 유일」) · UnitName 은 앞 이름만 줘요
            local me = UnitName("player") or ""
            mine = p.who == me or p.who:sub(1, #me + 1) == me .. " "
        end
        local body = p.text ~= "" and p.text or (p.kind == "s" and (mine and ("|cffffd96a" .. L("내 등록") .. "|r · " .. L("파티 찾는 중")) or L("파티 찾는 중")) or "")
        -- 채널 글이 붙었으면: 블리자드 메모 + 채널 글 (같으면 한 번만 · 메모가 없으면 채널 글만)
        if p.chan and p.chan.text and p.chan.text ~= "" then
            local ct = p.chan.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
            if body == "" then body = ct
            elseif ct ~= body then body = body .. "\n|cfff2b07e" .. L("채널") .. "|r  " .. ct end
        end
        if r.text.SetMaxLines then r.text:SetMaxLines(p.chan and 3 or 2) end
        r.text:SetText(body)
        -- 포에버엔 신청이 없어요: 파티 글 = [귓속말] 하나 (말 채워 두기) · 혼자 올린 사람 = [초대] + [귓속말]
        --   ([초대]는 내가 혼자이거나 파티장일 때만)
        local two = p.kind == "s" and not mine and (not ns.LFGCanInvite or ns.LFGCanInvite())
        r.ap:SetShown(two)
        r.wh:SetShown(not mine)
        r.ap:SetLabel(p.kind == "s" and L("초대") or L("신청"), true)
        r.ap:SetScript("OnClick", function()
            if p.kind == "s" then if ns.LFGInvite then ns.LFGInvite(p) end
            elseif ns.LFGApply then ns.LFGApply(p) end
        end)
        r.wh:ClearAllPoints()
        if two then r.wh:SetPoint("TOPRIGHT", r.ap, "BOTTOMRIGHT", 0, -5) else r.wh:SetPoint("TOPRIGHT", -4, -7) end
        r.wh:SetScript("OnClick", function()
            if p.kind == "b" and ns.LFGApply then ns.LFGApply(p)            -- 파티장 귓속말 + 처음 한 번 안내
            elseif ns.LFGWhisper then ns.LFGWhisper(p) end
        end)
        local th = r.text:GetStringHeight() or 14
        if sunL then
            r.sun:SetWidth(pb.colW - 12 - 12 - 70); r.sun:SetText(sunL)
            r.sun:ClearAllPoints(); r.sun:SetPoint("TOPLEFT", r.text, "BOTTOMLEFT", 0, -5); r.sun:Show()
            th = th + 5 + (r.sun:GetStringHeight() or 13)
        end
        local hh = math.max(top + th + 10, two and 64 or 40)
        r:SetHeight(hh)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", pb.clip, "TOPLEFT", 0, -y)
        r:Show()
        y = y + hh + 4
        if y > avail + 80 then break end
    end
    local none = #posts == 0
    pb.empty:SetShown(none); pb.post:SetShown(none)
    if none then pb.empty:SetText(isR and L("지금 이 공격대 모집 글이 없어요\n[새로 찾기]로 블리자드 공격대 목록을 받아 보세요") or L("지금 이 던전 파티 글이 없어요\n[새로 찾기]로 블리자드 목록을 받거나 내 파티를 올려 보세요")) end
    -- 대화 단추: 안 읽은 귓속말 수
    local un = ns.LFGUnread and ns.LFGUnread() or 0
    hero.PaintBtns()
    -- 우두머리 · 템
    local bb = h.bb
    -- 탭: 퀘스트면 그쪽이 그리고 끝
    local qmode = DB().qtop and ns.DQPaint and true or false
    h.pb:SetShown(not qmode); h.rc:SetShown(not qmode); h.qp:SetShown(qmode)
    hero.PaintBtns()
    if qmode then
        local ok, foot = pcall(ns.DQPaint, h.qp, key)
        h.qp.foot:SetText(ok and (foot or "") or "")
        return
    end
    if ns.DQHide then ns.DQHide() end
    bb.s:Show()
    local mine = ns.SunipMyClaim and ns.SunipMyClaim()
    local owners = {}
    for _, c in ipairs(ns.SunipClaimList and ns.SunipClaimList() or {}) do owners[c.id] = c.who end
    local flat = {}
    for _, b in ipairs(bosses) do
        flat[#flat + 1] = { boss = (b.num and (b.num .. ". ") or "") .. b.name }
        for _, id in ipairs(b.items) do flat[#flat + 1] = { id = id } end
    end
    local vis = #bb.lines
    bscroll = math.max(0, math.min(bscroll, #flat - vis))
    for i, r in ipairs(bb.lines) do
        local it = flat[i + bscroll]
        r.id = nil
        if not it then r:Hide()
        elseif it.boss then
            r.ic:Hide(); r.b:Hide()
            r.t:ClearAllPoints(); r.t:SetPoint("LEFT", 2, -2); r.t:SetPoint("RIGHT", r, "RIGHT", -4, 0)
            r.t:SetText(it.boss); r.t:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
            r:Show()
        else
            local id = it.id
            r.id = id
            r.ic:Show(); r.ic:SetTexture(ItemIcon(id))
            r.t:ClearAllPoints(); r.t:SetPoint("LEFT", r.ic, "RIGHT", 6, 0); r.t:SetPoint("RIGHT", r, "RIGHT", -66, 0)
            local txt = ItemName(id)
            if g[id] then txt = txt .. "  |cfff29fb8★ BiS|r" end
            local who = owners[id]
            -- 파티 채팅 선입 목록에 있으면 금색 「목록 · 줄임말」 (짐작이면 흐리게)
            local pa, pguess = nil, nil
            if ns.SunipPartyOf then pa, pguess = ns.SunipPartyOf(id) end
            if pa then txt = txt .. (pguess and ("  |cffb09a60" .. L("목록?") .. " " .. pa .. "|r") or ("  |cffffd36b" .. L("목록") .. " · " .. pa .. "|r")) end
            r.t:SetText(txt); r.t:SetTextColor(QColor(id))
            r.b:Show()
            -- 단추: 비었으면 [선입] · 누가 선입했으면 그 사람 이름 (내 것이면 빨강)
            local pre = not IsInGroup() and PRE.Has(key, id)
            if pre then
                r.b:SetLabel(L("내 선입"), true)
            elseif who then
                -- 이름은 넉 자까지 (글자 단위로 잘라요 · 한글이 깨지지 않게)
                local nm, n = "", 0
                for ch in who:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
                    n = n + 1; if n > 4 then nm = nm .. ".."; break end
                    nm = nm .. ch
                end
                r.b:SetLabel(id == mine and L("내 선입") or nm, id == mine)
            else
                r.b:SetLabel(L("선입"), false)
            end
            r.b:SetScript("OnClick", function(self)
                -- 혼자일 때는 미리 선입 (여러 개 · 다시 누르면 빼기) · 파티면 누구 선입인지 고르기
                if not IsInGroup() then PRE.Toggle(key, id); Paint() else ClaimMenu(self, id, key) end
            end)
            r:Show()
        end
    end
    -- 지금 파티 선입
    local parts = {}
    for _, c in ipairs(ns.SunipClaimList and ns.SunipClaimList() or {}) do
        parts[#parts + 1] = c.who .. " = " .. (c.id == ns.SUNIP_ANY and L("도면 전부") or ItemName(c.id))
    end
    local pl = ns.db.sunip and ns.db.sunip.partyList
    local preN = #PRE.List(key)
    if not IsInGroup() then
        local lv, spec = PRE.Me()
        bb.foot:SetText(preN > 0 and (L("미리 고른 선입 · %s · %d레벨 %s · 파티 글 [귓말]에 같이 들어가요")):format(ItemName(PRE.List(key)[1]), lv, spec)
            or L("혼자일 때 [선입]으로 하나 골라 두면 귓말에 같이 들어가요"))
    elseif #parts == 0 and pl then
        -- 파티 채팅으로 받은 선입 목록
        local f1, f2 = 0, 0
        for _, e in ipairs(pl.items) do if e.id or e.guess then f1 = f1 + 1 else f2 = f2 + 1 end end
        bb.foot:SetText((L("파티 채팅 선입 목록 · %s · %d개 (이 던전에서 찾음 %d)")):format(pl.by or "?", #pl.items, f1))
    else
        bb.foot:SetText(#parts > 0 and (L("파티 선입") .. ": " .. table.concat(parts, "  ·  ")) or L("아직 선입이 없어요 · 템 옆 [선입]을 눌러요"))
    end
    bb.say:SetShown(#parts > 0 and IsInGroup() and not IsInRaid())
end

----------------------------------------------------------------------
-- 파티찾기 채널 (C1 알림 띠 · C2 설정): 들어가기 · 채팅창에서 숨기기 · 접속할 때 자동
----------------------------------------------------------------------
local function LFGName() return (GetLocale and GetLocale() == "koKR") and "파티찾기" or "LookingForGroup" end
local function ChanJoined()
    if ns.LFGChannelId then return ns.LFGChannelId() ~= nil end
    local ok, id = pcall(GetChannelName, LFGName()); return ok and type(id) == "number" and id > 0
end
local function TradeJoined()
    for i = 1, 20 do
        local ok, id, name = pcall(GetChannelName, i)
        if ok and type(name) == "string" and (name:find("거래", 1, true) or name:find("Trade", 1, true)) then return true end
    end
    return false
end
local function ChatFrames()
    local out = {}
    for i = 1, (NUM_CHAT_WINDOWS or 10) do local cf = _G["ChatFrame" .. i]; if cf then out[#out + 1] = cf end end
    return out
end
local function ChanShowInChat(show)
    local nm = LFGName()
    for i, cf in ipairs(ChatFrames()) do
        if show then
            if i == 1 then
                if ChatFrame_AddChannel then pcall(ChatFrame_AddChannel, cf, nm) elseif cf.AddChannel then pcall(cf.AddChannel, cf, nm) end
            end
        else
            if ChatFrame_RemoveChannel then pcall(ChatFrame_RemoveChannel, cf, nm) elseif cf.RemoveChannel then pcall(cf.RemoveChannel, cf, nm) end
        end
    end
end
local function ChanJoin(hide)
    if ChanJoined() then if hide then ChanShowInChat(false) end return end
    local nm = LFGName()
    local f = JoinPermanentChannel or JoinChannelByName
    if f then pcall(f, nm) end
    -- 채널 번호가 잡힌 뒤에 채팅창에서 빼거나 넣어요
    C_Timer.After(1, function() ChanShowInChat(not hide) end)
    C_Timer.After(1.5, function() if Paint then Paint() end; if S and S.set and S.set:IsShown() then S.set.Paint() end end)
end
local function ChanLeave()
    local f = LeaveChannelByName
    if f then pcall(f, LFGName()) end
    C_Timer.After(1, function() if Paint then Paint() end; if S and S.set and S.set:IsShown() then S.set.Paint() end end)
end
ns.DungeonChanJoin = ChanJoin
do  -- 접속할 때 자동으로 들어가기 (일반 · 거래가 먼저 자리 잡게 조금 뒤에)
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function(self, _, isLogin, isReload)
        if not (isLogin or isReload) then return end
        C_Timer.After(8, function()
            local d = ns.db and ns.db.dungeon
            if not d then return end
            if d.chanAuto then ChanJoin(d.chanHide) elseif d.chanHide and ChanJoined() then ChanShowInChat(false) end
        end)
    end)
end

----------------------------------------------------------------------
-- 「설정」 탭
----------------------------------------------------------------------
local function Check(p, label, hint, get, set)
    local b = CreateFrame("Button", nil, p); b:SetHeight(hint and 38 or 24)
    b.box = CreateFrame("Frame", nil, b); b.box:SetSize(16, 16); b.box:SetPoint("TOPLEFT", 0, -2)
    Box(b.box, { 0.05, 0.05, 0.05 }, { 0.6, 0.52, 0.34 }, 1, 1)
    b.ck = ns.Font(b.box, 13, GOLD); b.ck:SetPoint("CENTER", 0, 0)
    b.t = Font(b, 13); b.t:SetPoint("TOPLEFT", 26, -2); b.t:SetText(L(label))
    if hint then b.h = Font(b, 11, DIM); b.h:SetPoint("TOPLEFT", 26, -20); b.h:SetText(L(hint)) end
    b.Paint = function() b.ck:SetText(get() and "v" or "") end
    b:SetScript("OnClick", function() set(not get()); b.Paint() end)
    return b
end
function BuildSet()
    local f = CreateFrame("Frame", nil, S); f:SetPoint("TOPLEFT", PAD, -TOP); f:SetSize(SET_W, SET_H)
    S.set = f
    local hd = Font(f, 13.5, GOLD); hd:SetPoint("TOPLEFT", 18, -16); hd:SetText(L("르엘 던전"))
    local c1 = Check(f, "던전 기능을 이 창 하나로 모으기", "끄면 파티 찾기 · 선입 · BiS가 예전처럼 따로 열려요 (/reload 뒤에)",
        function() return DB().hub ~= false end, function(v) DB().hub = v and true or false end)
    c1:SetPoint("TOPLEFT", 18, -42); c1:SetPoint("RIGHT", f, "RIGHT", -18, 0)
    local c2 = Check(f, "열 때 지금 상황에 맞는 탭 먼저", "파티 없음 → 파티 찾기 · 파티 → 선입 · 던전 안 → 던전 (직접 고르면 5분 동안 그 탭)",
        function() return DB().auto ~= false end, function(v) DB().auto = v and true or false end)
    c2:SetPoint("TOPLEFT", c1, "BOTTOMLEFT", 0, -8); c2:SetPoint("RIGHT", f, "RIGHT", -18, 0)
    local c3 = Check(f, "창 모양을 와우처럼 (금색)", "파티 찾기 · 선입 · 내 BiS 창의 분홍을 와우 금색으로 (끄면 르엘 분홍 · /reload 뒤에)",
        function() return DB().look ~= "leel" end, function(v) DB().look = (not v) and "leel" or nil end)
    c3:SetPoint("TOPLEFT", c2, "BOTTOMLEFT", 0, -8); c3:SetPoint("RIGHT", f, "RIGHT", -18, 0)
    local hd2 = Font(f, 13.5, GOLD); hd2:SetPoint("TOPLEFT", c3, "BOTTOMLEFT", 0, -18); hd2:SetText(L("기능별 설정 (르엘 허브)"))
    local bt = {
        { "파티 찾기", "LeelUI_LFGBoard" }, { "선입 보드", "LeelUI_Sunip" }, { "주사위", "LeelUI_Roll" },
    }
    local prev
    for i, e in ipairs(bt) do
        local b = Btn(f, L(e[1]), false, 110)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 8, 0) else b:SetPoint("TOPLEFT", hd2, "BOTTOMLEFT", 0, -10) end
        b:SetScript("OnClick", function() if ns.ToggleHub then ns:ToggleHub(e[2]) end end)
        prev = b
    end
    -- 파티찾기 채널 (C2)
    local hd3 = Font(f, 13.5, GOLD); hd3:SetPoint("TOPLEFT", hd2, "BOTTOMLEFT", 0, -50); hd3:SetText(L("파티찾기 채널"))
    local function StatusRow(anchor, label, hint)
        local r = CreateFrame("Frame", nil, f); r:SetHeight(38)
        r:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -8); r:SetPoint("RIGHT", f, "RIGHT", -18, 0)
        r.t = Font(r, 13); r.t:SetPoint("TOPLEFT", 0, -2); r.t:SetText(L(label))
        r.st = Font(r, 11, TXT); r.st:SetPoint("LEFT", r.t, "RIGHT", 10, 0)
        r.h = Font(r, 11, DIM); r.h:SetPoint("TOPLEFT", 0, -20); r.h:SetText(L(hint))
        r.b = Btn(r, L("들어가기"), true, 80); r.b:SetPoint("RIGHT", 0, 0)
        return r
    end
    local ch1 = StatusRow(hd3, "파티찾기", "파티 글 대부분이 여기에 올라와요 · 들어가 있어야 이 창에 채널 글이 떠요")
    ch1.b:SetScript("OnClick", function() if ChanJoined() then ChanLeave() else ChanJoin(DB().chanHide) end end)
    local ch2 = StatusRow(ch1, "거래", "대도시에 있으면 게임이 알아서 들어가요 · 「언더 출발」 같은 글이 거래에도 많아요")
    ch2.b:Hide()
    local c4 = Check(f, "접속할 때 파티찾기 채널에 자동으로 들어가기", "나갔다 들어와도 · 다른 캐릭터여도 (접속하고 몇 초 뒤에)",
        function() return DB().chanAuto == true end, function(v) DB().chanAuto = v and true or nil; if v then ChanJoin(DB().chanHide) end end)
    c4:SetPoint("TOPLEFT", ch2, "BOTTOMLEFT", 0, -10); c4:SetPoint("RIGHT", f, "RIGHT", -18, 0)
    local c5 = Check(f, "채팅창에는 숨기기", "채널엔 들어가 있되 파티 글은 이 창에서만 봐요",
        function() return DB().chanHide == true end, function(v) DB().chanHide = v and true or nil; if ChanJoined() then ChanShowInChat(not v) end end)
    c5:SetPoint("TOPLEFT", c4, "BOTTOMLEFT", 0, -8); c5:SetPoint("RIGHT", f, "RIGHT", -18, 0)
    local c6 = Check(f, "거래 채널 파티 글도 읽기", "던전 이름 · 구함 같은 글만 골라요 (사고팔기 글은 빼요)",
        function() return DB().readTrade == true end, function(v) DB().readTrade = v and true or nil end)
    c6:SetPoint("TOPLEFT", c5, "BOTTOMLEFT", 0, -8); c6:SetPoint("RIGHT", f, "RIGHT", -18, 0)
    local function PaintChan()
        local j = ChanJoined()
        ch1.st:SetText(j and L("들어가 있어요") or L("안 들어가 있어요")); ch1.st:SetTextColor(unpack(j and { 0.55, 0.9, 0.55 } or { 1, 0.5, 0.45 }))
        ch1.b:SetLabel(j and L("나가기") or L("들어가기"), not j)
        local t = TradeJoined()
        ch2.st:SetText(t and L("들어가 있어요") or L("안 들어가 있어요 (대도시에서만)")); ch2.st:SetTextColor(unpack(t and { 0.55, 0.9, 0.55 } or DIM))
    end
    local tip = Font(f, 11, DIM); tip:SetPoint("BOTTOMLEFT", 18, 16); tip:SetWordWrap(true); tip:SetWidth(SET_W - 36)
    tip:SetText(L("미니맵 르엘 BiS 단추 · /파찾 · /선입 · /르엘bis · 캐릭터 창 BiS 단추가 모두 이 창을 열어요"))
    f.Paint = function() c1.Paint(); c2.Paint(); c3.Paint(); c4.Paint(); c5.Paint(); c6.Paint(); PaintChan() end
    f:Hide()
end

----------------------------------------------------------------------
-- D3: 예전 길은 모두 이 창의 그 탭으로
----------------------------------------------------------------------
ns.LFGBoardOpen = function(...)
    if HubOn() then
        if not (S and S:IsShown() and cur == "home") then Open("home") end
        -- 파티 찾기에서 고른 던전을 그대로 (알림 · 귓속말에서 열 때)
        local k = ns.LFGCurrentSel and ns.LFGCurrentSel()
        if k and k ~= selKey then ns.DungeonSelect(k) end
        return
    end
    if oLFGOpen then return oLFGOpen(...) end
end
ns.LFGBoardToggle = function(...)
    if HubOn() then return Toggle("home") end
    if oLFGToggle then return oLFGToggle(...) end
end
ns.SunipToggle = function(...)
    if HubOn() then return Toggle("sunip") end
    if oSunip then return oSunip(...) end
end
ns.BiSToggle = function(...)
    if HubOn() then return Toggle("bis") end
    if oBiS then return oBiS(...) end
end
-- 선입 시험도 이 창 안에서
local oSunipTest = ns.SunipTest
ns.SunipTest = function(...)
    if oSunipTest then oSunipTest(...) end
    if HubOn() then Open("sunip") end
end

-- 주사위 기록장도 이 창의 탭으로
ns.RollLog = function(show)
    if HubOn() and show ~= false then
        if show == nil and S and S:IsShown() and cur == "log" then S:Hide() return end
        return Open("log")
    end
    if oRollLog then return oRollLog(show) end
end

function ns.DungeonShown() return S and S:IsShown() and cur == "home" or false end
function ns.DungeonClose() if S then S:Hide() end end
function ns.DungeonSelect(key)
    if not key then return end
    if selKey ~= key and ns.LFGPreClear then ns.LFGPreClear() end
    DB().tab = RX.Is(key) and "raid" or "dungeon"
    selKey = key; bscroll = 0
    if S and S:IsShown() and cur == "home" then Paint() end
end

function ns.DungeonSelKey() return selKey end
function ns.DungeonRepaint() if S and S:IsShown() and cur == "home" and Paint then Paint() end end

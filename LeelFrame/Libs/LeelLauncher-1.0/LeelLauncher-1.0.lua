-- LeelLauncher-1.0
-- 르엘 단독 애드온들이 미니맵 단추 하나를 같이 써요 (B 규칙)
--   * 단독판이 1개면: 그 애드온 아이콘 · 클릭하면 바로 그 기능
--   * 2개 이상이면: 르엘 토끼 단추 하나 · 클릭하면 목록이 펼쳐짐
--   * 르엘 UI(통합판)가 켜져 있으면 단추를 만들지 않아요 (르엘 UI 단추 · 허브가 맡음)
-- LibStub 라이브러리라 여러 애드온이 들고 있어도 가장 새 판 하나만 돌아요.
--
-- lib:Register({
--     id = "LeelSpot", title = "Leel Spot",
--     icon = "Interface\\AddOns\\LeelSpot\\media\\icon",
--     groupIcon = "Interface\\AddOns\\LeelSpot\\media\\leel",   -- 배지 없는 통합판 토끼
--     db = LeelSpotDB.minimap,          -- 단추 자리 저장 (먼저 등록한 애드온 것을 씀)
--     T = function(s) return s end,     -- 번역
--     desc = function() return "..." end,
--     state = function() return true end,      -- 켜짐/꺼짐이 있으면 (없으면 nil)
--     wantButton = function() return true end, -- 이 애드온이 단추를 원하나 (설정)
--     tipLeft = function() return "끄기" end,  -- 툴팁: 왼쪽 클릭 설명
--     tipRight = function() return "설정" end,
--     onLeft = function() end, onRight = function() end,
-- })
-- lib:Update()  -- 켜짐/꺼짐이나 단추 설정이 바뀌면

local MAJOR, MINOR = "LeelLauncher-1.0", 1
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

lib.entries = lib.entries or {}
local entries = lib.entries

local PINK = { 0.949, 0.702, 0.761 }
local INK = { 0.125, 0.094, 0.086 }

local function LeelUILoaded()
    local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if not f then return _G.LeelUI ~= nil end
    local ok, loaded = pcall(f, "LeelUI")
    return (ok and loaded) and true or false
end
lib.LeelUILoaded = LeelUILoaded

local function T(s)
    local e = entries[1]
    if e and e.T then
        local ok, r = pcall(e.T, s)
        if ok and r then return r end
    end
    return s
end

local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, r = pcall(fn, ...)
    if ok then return r end
    return nil
end

-- 단추에 들어갈 애드온 (단추를 원하는 것만)
local function Visible()
    local out = {}
    for _, e in ipairs(entries) do
        if Call(e.wantButton) ~= false then out[#out + 1] = e end
    end
    return out
end

----------------------------------------------------------------------
-- 펼침 목록
----------------------------------------------------------------------
-- 둥근 사각형: 원 그림 네 귀퉁이 + 사각형 셋 (원 그림이 없으면 그냥 사각형)
local function Round(f, r, c, sub, inset, circle)
    local W = "Interface\\Buttons\\WHITE8X8"
    local function T(tex) local t = f:CreateTexture(nil, "BACKGROUND", nil, sub); t:SetTexture(tex); t:SetVertexColor(c[1], c[2], c[3], c[4] or 1); return t end
    if not circle then
        local t = T(W); t:SetPoint("TOPLEFT", inset, -inset); t:SetPoint("BOTTOMRIGHT", -inset, inset); return
    end
    for point, tc in pairs({ TOPLEFT = { 0, .5, 0, .5 }, TOPRIGHT = { .5, 1, 0, .5 }, BOTTOMLEFT = { 0, .5, .5, 1 }, BOTTOMRIGHT = { .5, 1, .5, 1 } }) do
        local t = T(circle); t:SetTexCoord(unpack(tc)); t:SetSize(r, r)
        t:SetPoint(point, f, point, point:find("LEFT") and inset or -inset, point:find("TOP") and -inset or inset)
    end
    local m = T(W); m:SetPoint("TOPLEFT", inset + r, -inset); m:SetPoint("BOTTOMRIGHT", -inset - r, inset)
    local l = T(W); l:SetPoint("TOPLEFT", inset, -inset - r); l:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", inset + r, inset + r)
    local rr = T(W); rr:SetPoint("TOPRIGHT", -inset, -inset - r); rr:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", -inset - r, inset + r)
end

local fly
local function Fly()
    if fly then return fly end
    fly = CreateFrame("Frame", "LeelLauncherFlyout", UIParent)
    fly:SetFrameStrata("DIALOG")
    fly:SetClampedToScreen(true)
    -- 둥근 판 (분홍 테두리 1px)
    local circle = (entries[1] and entries[1].circle)
    Round(fly, 12, { PINK[1], PINK[2], PINK[3], 0.8 }, 0, 0, circle)
    Round(fly, 11, { 0.05, 0.035, 0.04, 0.95 }, 1, 1, circle)
    fly:Hide()
    fly.head = fly:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    fly.head:SetPoint("TOPLEFT", 10, -7)
    fly.rows = {}
    fly:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    fly:SetScript("OnHide", function(self) pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    fly:SetScript("OnEvent", function(self)
        -- 목록 바깥을 누르면 닫기 (단추를 누른 건 단추가 알아서)
        if self:IsMouseOver() or (lib.button and lib.button:IsMouseOver()) then return end
        self:Hide()
    end)
    return fly
end

local function Row(i)
    local f = Fly()
    local r = f.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, f)
    r:SetHeight(26)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.hl = r:CreateTexture(nil, "BACKGROUND")
    r.hl:SetAllPoints(); r.hl:SetColorTexture(PINK[1], PINK[2], PINK[3], 0.15); r.hl:Hide()
    if entries[1] and entries[1].pill then   -- 마우스 올림도 알약 모양
        r.hl:SetTexture(entries[1].pill); pcall(r.hl.SetTextureSliceMargins, r.hl, 9, 9, 9, 9)
        r.hl:SetVertexColor(PINK[1], PINK[2], PINK[3], 0.18)
    end
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 6, 0)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.text:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
    r.text:SetTextColor(PINK[1], PINK[2], PINK[3])
    r.state = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r.state:SetPoint("RIGHT", -8, 0)
    r:SetScript("OnEnter", function(self) self.hl:Show() end)
    r:SetScript("OnLeave", function(self) self.hl:Hide() end)
    r:SetScript("OnClick", function(self, btn)
        local e = self.entry
        if not e then return end
        if btn == "RightButton" then Call(e.onRight) else Call(e.onLeft) end
        lib:Update()
        f:Hide()
    end)
    f.rows[i] = r
    return r
end

local function ShowFly(anchor)
    local f = Fly()
    local list = Visible()
    f.head:SetText(T("르엘") .. " · " .. #list)
    local w = 150
    for i, e in ipairs(list) do
        local r = Row(i)
        r.entry = e
        r.icon:SetTexture(e.icon)
        r.text:SetText(e.title)
        local st = Call(e.state)
        if st == nil then r.state:SetText("") else r.state:SetText(st and T("켜짐") or T("꺼짐")) end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 4, -22 - (i - 1) * 26)
        r:SetPoint("TOPRIGHT", -4, -22 - (i - 1) * 26)
        r:Show()
        w = math.max(w, 6 + 20 + 8 + r.text:GetStringWidth() + 16 + r.state:GetStringWidth() + 10)
    end
    for i = #list + 1, #f.rows do f.rows[i]:Hide() end
    f:SetSize(w + 8, 26 + #list * 26)
    f:ClearAllPoints()
    -- 화면 오른쪽에 있는 단추면 왼쪽으로 펼쳐요
    local x = anchor:GetCenter() or 0
    if x > (UIParent:GetWidth() / 2) then
        f:SetPoint("TOPRIGHT", anchor, "BOTTOMLEFT", 0, 4)
    else
        f:SetPoint("TOPLEFT", anchor, "BOTTOMRIGHT", 0, 4)
    end
    GameTooltip:Hide()
    f:Show()
end

----------------------------------------------------------------------
-- 툴팁
----------------------------------------------------------------------
local function Tip(tt, e)
    local st = Call(e.state)
    local head = e.title
    if st ~= nil then
        head = head .. "  " .. (st and ("|cff8fe0a0" .. T("켜짐") .. "|r") or ("|cff9c8e8a" .. T("꺼짐") .. "|r"))
    end
    tt:AddLine(head, PINK[1], PINK[2], PINK[3])
    local d = Call(e.desc)
    if d then tt:AddLine(d, 0.81, 0.77, 0.74, true) end
    local l, r = Call(e.tipLeft), Call(e.tipRight)
    if l then tt:AddLine("|cffffd21f" .. T("왼쪽 클릭") .. "|r " .. l, 1, 1, 1) end
    if r then tt:AddLine("|cffffd21f" .. T("오른쪽 클릭") .. "|r " .. r, 1, 1, 1) end
end
lib.Tip = Tip

----------------------------------------------------------------------
-- 미니맵 단추 (LibDBIcon)
----------------------------------------------------------------------
local LDB = LibStub("LibDataBroker-1.1", true)
local Icon = LibStub("LibDBIcon-1.0", true)
local NAME = "Leel"

----------------------------------------------------------------------
-- 미니맵 나침반 단추의 애드온 목록: 르엘 UI가 없을 때만 한 줄씩 넣어요
--   (.toc의 AddonCompartmentFunc로 넣으면 르엘 UI가 켜져 있어도 따로 한 줄이 생겨서 코드로 넣어요)
----------------------------------------------------------------------
lib.inCompartment = lib.inCompartment or {}
local function AddToCompartment(e)
    local comp = _G.AddonCompartmentFrame
    if lib.inCompartment[e.id] or LeelUILoaded() or not (comp and comp.RegisterAddon) then return end
    lib.inCompartment[e.id] = true
    pcall(comp.RegisterAddon, comp, {
        text = e.title, icon = e.icon, notCheckable = true, registerForAnyClick = true,
        func = function(_, data)
            local btn = data and data.buttonName
            if btn == "RightButton" then Call(e.onRight) else Call(e.onLeft) end
            lib:Update()
        end,
        funcOnEnter = function(button)
            GameTooltip:SetOwner(button, "ANCHOR_LEFT")
            Tip(GameTooltip, e)
            GameTooltip:Show()
        end,
        funcOnLeave = function() GameTooltip:Hide() end,
    })
end

local function Build()
    if LeelUILoaded() or #entries == 0 then return end
    for _, e in ipairs(entries) do AddToCompartment(e) end
    if lib.built or not (LDB and Icon) then return end
    lib.built = true
    lib.obj = LDB:NewDataObject(NAME, {
        type = "launcher",
        text = "Leel",
        icon = entries[1].groupIcon or entries[1].icon,
        OnClick = function(self, btn)
            local list = Visible()
            if #list == 1 then
                local e = list[1]
                if btn == "RightButton" then Call(e.onRight) else Call(e.onLeft) end
                lib:Update()
                return
            end
            if fly and fly:IsShown() then fly:Hide() else ShowFly(self) end
        end,
        OnTooltipShow = function(tt)
            if fly and fly:IsShown() then return end
            local list = Visible()
            if #list == 1 then Tip(tt, list[1]) return end
            tt:AddLine(T("르엘"), PINK[1], PINK[2], PINK[3])
            for _, e in ipairs(list) do tt:AddLine(e.title, 0.95, 0.89, 0.85) end
        end,
    })
    -- 단추 자리는 먼저 등록한 애드온 설정에 저장 (lib 쪽 hide 값은 아래 Update가 맞춰요)
    local db = entries[1].db or {}
    Icon:Register(NAME, lib.obj, db)
    lib.button = Icon.GetMinimapButton and Icon:GetMinimapButton(NAME) or nil
    -- 르엘 UI 미니맵 서랍과 이름 겹침 없이 · 나침반 목록에는 각 애드온 toc가 따로 들어가요
    lib:Update()
end

function lib:Update()
    if not lib.obj then return end
    local list = Visible()
    local dim = false
    if #list == 1 then
        lib.obj.icon = list[1].icon
        dim = Call(list[1].state) == false   -- 꺼져 있으면 단추 토끼를 흐리게
    else
        lib.obj.icon = (entries[1] and (entries[1].groupIcon or entries[1].icon)) or lib.obj.icon
    end
    local c = dim and 0.45 or 1
    lib.obj.iconR, lib.obj.iconG, lib.obj.iconB = c, c, c
    if #list == 0 then Icon:Hide(NAME) else Icon:Show(NAME) end
    if fly and fly:IsShown() then fly:Hide() end
end

function lib:Register(e)
    if type(e) ~= "table" or not e.id then return end
    local found = false
    for i, old in ipairs(entries) do
        if old.id == e.id then entries[i] = e; found = true end
    end
    if not found then entries[#entries + 1] = e end
    -- 같은 순간(PLAYER_LOGIN)에 등록하는 다른 르엘 애드온을 기다렸다가 한 번에
    if not lib.built then
        if C_Timer and C_Timer.After then
            C_Timer.After(0.5, Build)
        else
            Build()
        end
    else
        AddToCompartment(e)
        lib:Update()
    end
end

-- 나침반 목록 · 다른 곳에서 툴팁을 그릴 때 (애드온 하나만)
function lib:ShowTip(owner, id)
    for _, e in ipairs(entries) do
        if e.id == id then
            GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
            Tip(GameTooltip, e)
            GameTooltip:Show()
            return
        end
    end
end

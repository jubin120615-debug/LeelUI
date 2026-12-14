-- Leel Frame / Meter.lua
-- 작은 측정기: 프레임 · 지연 · 등급 (끌어서 옮기기 · 우클릭 = 창 열기)

local ADDON, ns = ...
local C = ns.C
local m

local function Build()
    m = CreateFrame("Button", "LeelFrameMeter", UIParent)
    m:SetSize(150, 24); m:SetFrameStrata("MEDIUM"); m:SetClampedToScreen(true)
    m:SetMovable(true); m:EnableMouse(true); m:RegisterForDrag("LeftButton"); m:RegisterForClicks("RightButtonUp")
    ns.RoundPlate(m, 12, { 0.11, 0.08, 0.075, 0.88 }, C.edge)
    m.t = ns.Font(m, 13, C.tx); m.t:SetPoint("CENTER")
    local pos = ns.db.meterPos
    if pos then m:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3]) else m:SetPoint("TOP", 0, -8) end
    m:SetScript("OnDragStart", m.StartMoving)
    m:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, _, x, y = self:GetPoint()
        ns.db.meterPos = { p, x, y }
    end)
    m:SetScript("OnClick", function() ns.Toggle() end)
    m:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine("Leel Frame", 0.95, 0.7, 0.76)
        GameTooltip:AddLine("끌어서 옮겨요 · 오른쪽 클릭 = 창", 1, 1, 1); GameTooltip:Show()
    end)
    m:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local acc = 0
    m:SetScript("OnUpdate", function(self, el)
        acc = acc + el
        if acc < 1 then return end
        acc = 0
        local fps = GetFramerate() or 0
        local _, _, home, world = GetNetStats()
        local col = fps >= 60 and "|cff8fd18f" or (fps >= 40 and "|cffffd36b" or "|cffff8a8a")
        local w = ns.TIER_NAME[ns.Tier()] or ""
        self.t:SetText(("%s%d fps|r  |cff8a7a76·|r  %d ms  |cff8a7a76·|r  |cfff2b3c2%s|r"):format(col, fps, world or home or 0, w))
        self:SetWidth(self.t:GetStringWidth() + 26)
    end)
end

function ns.MeterScale()
    if m and ns.PixelScale then m:SetScale(ns.PixelScale(1)) end
end

function ns.MeterUpdate()
    if not ns.db then return end
    if ns.db.meter then
        if not m then Build() end
        ns.MeterScale()
        m:Show()
    elseif m then
        m:Hide()
    end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() ns.MeterUpdate() end)

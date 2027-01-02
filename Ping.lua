-- LeelUI / Ping.lua
-- 바닥 핑 (2027-01-02 · 시안 1번 + Alt 클릭)
--   Alt + 왼쪽 클릭 = 게임 핑 키를 그대로 불러요 (가리키는 곳에 바로)
--   Alt + 휠 클릭 (바꿀 수 있음) = 마우스 자리에 핑 바퀴: 안쪽 핑 넷 · 바깥 바닥 징표 여덟 · 가운데 토끼 = 바닥 징표 모두 지우기
--   핑과 바닥 징표는 보호된 기능이라 누르는 일은 모두 게임의 보안 단추가 해요 (그래서 전투 중에도 열려요)
local _, ns = ...
local M = ns.MEDIA
local function L(s) return ns.L and ns.L(s) or s end
local function DB() return ns.db or {} end

local WHEELKEY = "ALT-BUTTON3"
-- { /ping 번호, 이름, 색, 게임 그림 이름, 도 (위 = 90) }
local PINGS = {
    { 1, "공격", { 1.00, 0.42, 0.37 }, "Attack", 90 },
    { 2, "주의", { 1.00, 0.79, 0.30 }, "Warning", 0 },
    { 4, "도움", { 0.44, 0.88, 0.54 }, "Assist", 270 },
    { 3, "가는 중", { 0.42, 0.78, 1.00 }, "OnMyWay", 180 },
}
-- 대상 징 그림 번호 (별 동그라미 마름모 세모 달 네모 가위 해골) → 바닥 징표 번호
local WMARK = { 5, 6, 3, 2, 7, 1, 4, 8 }
local R1, R2 = 74, 130

local shade, ring, catch, key, tip
local owner = CreateFrame("Frame")

local function Disc(p, size, layer, sub, tex)
    local t = p:CreateTexture(nil, layer, nil, sub or 0)
    t:SetTexture(M .. (tex or "circle")); t:SetSize(size, size); t:SetPoint("CENTER")
    return t
end
local function PingArt(t, name)
    local a = "Ping_Wheel_Icon_" .. name
    local ok, info = pcall(function() return C_Texture.GetAtlasInfo(a) end)
    if ok and info then t:SetAtlas(a); return true end
end

local function Build()
    if ring then return end
    -- 바깥을 누르면 닫혀요
    shade = CreateFrame("Button", "LeelUI_PingShade", UIParent, "SecureHandlerClickTemplate,SecureHandlerShowHideTemplate")
    shade:SetAllPoints(UIParent); shade:SetFrameStrata("FULLSCREEN"); shade:RegisterForClicks("AnyUp"); shade:Hide()
    shade:SetAttribute("_onclick", [[ self:Hide() ]])
    shade:SetAttribute("_onshow", [[ self:SetBindingClick(true, "ESCAPE", self, "LeftButton") ]])
    shade:SetAttribute("_onhide", [[ self:ClearBindings() ]])

    ring = CreateFrame("Frame", "LeelUI_PingRing", shade, "SecureHandlerBaseTemplate")
    ring:SetSize(300, 300); ring:SetPoint("CENTER"); ring:SetClampedToScreen(true)
    local bg = Disc(ring, 300, "BACKGROUND"); bg:SetVertexColor(0.08, 0.05, 0.06, 0.42)

    -- 고른 뒤: 화면 전체가 단추가 돼요 · 누른 자리에 찍고 사라져요
    catch = CreateFrame("Button", "LeelUI_PingCatch", UIParent, "SecureActionButtonTemplate,SecureHandlerShowHideTemplate")
    catch:SetAllPoints(UIParent); catch:SetFrameStrata("FULLSCREEN"); catch:Hide()
    catch:RegisterForClicks("AnyUp"); catch:SetAttribute("useOnKeyDown", false)
    catch:SetAttribute("type1", "macro")          -- 오른쪽 클릭은 할 일이 없어서 그냥 닫혀요
    catch:SetAttribute("_onshow", [[ self:SetBindingClick(true, "ESCAPE", self, "RightButton") ]])
    catch:SetAttribute("_onhide", [[ self:ClearBindings() ]])
    SecureHandlerWrapScript(catch, "OnClick", shade, [[ self:Hide() ]])

    local function Petal(name, x, y, size, say)
        local b = CreateFrame("Button", name, ring, "SecureHandlerClickTemplate")
        b:SetSize(size, size); b:SetPoint("CENTER", x, y); b:RegisterForClicks("LeftButtonUp")
        b:SetFrameRef("shade", shade); b:SetFrameRef("catch", catch)
        b:SetAttribute("say", say)
        b:SetAttribute("_onclick", [[
            local c = self:GetFrameRef("catch")
            c:SetAttribute("macrotext1", self:GetAttribute("say"))
            self:GetFrameRef("shade"):Hide()
            c:Show()
        ]])
        return b
    end
    local pingCmd, markCmd = _G.SLASH_PING1 or "/ping", _G.SLASH_WORLD_MARKER1 or "/wm"
    for i, p in ipairs(PINGS) do
        local a, c = math.rad(p[5]), p[3]
        local b = Petal("LeelUI_PingP" .. i, R1 * math.cos(a), R1 * math.sin(a), 62, pingCmd .. " [@cursor] " .. p[1])
        local edge = Disc(b, 62, "BACKGROUND", 0); edge:SetVertexColor(c[1], c[2], c[3], 1)
        local fill = Disc(b, 57, "BACKGROUND", 1); fill:SetVertexColor(0.12, 0.085, 0.10, 1)
        local ic = b:CreateTexture(nil, "ARTWORK"); ic:SetSize(28, 28); ic:SetPoint("CENTER", 0, 7)
        if not PingArt(ic, p[4]) then ic:SetTexture(M .. "circle"); ic:SetSize(14, 14); ic:SetVertexColor(c[1], c[2], c[3], 1) end
        local t = b:CreateFontString(nil, "OVERLAY"); t:SetFont(ns.FONT, 11, "OUTLINE"); t:SetPoint("CENTER", 0, -15); t:SetText(L(p[2]))
        b:HookScript("OnEnter", function() fill:SetVertexColor(c[1] * 0.55, c[2] * 0.55, c[3] * 0.55, 1) end)
        b:HookScript("OnLeave", function() fill:SetVertexColor(0.12, 0.085, 0.10, 1) end)
        b:HookScript("OnHide", function() fill:SetVertexColor(0.12, 0.085, 0.10, 1) end)
        b:HookScript("PreClick", function() tip.pick = { L(p[2]), c, p[4] } end)
    end
    for i, w in ipairs(WMARK) do
        local a = math.rad(90 - 22.5 - (i - 1) * 45)
        local b = Petal("LeelUI_PingM" .. i, R2 * math.cos(a), R2 * math.sin(a), 38, markCmd .. " [@cursor] " .. w)
        local edge = Disc(b, 38, "BACKGROUND", 0); edge:SetVertexColor(1, 0.76, 0.82, 0.55)
        local fill = Disc(b, 35, "BACKGROUND", 1); fill:SetVertexColor(0.12, 0.085, 0.10, 1)
        local ic = b:CreateTexture(nil, "ARTWORK"); ic:SetSize(21, 21); ic:SetPoint("CENTER")
        ic:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i)
        b:HookScript("OnEnter", function() edge:SetVertexColor(1, 0.76, 0.82, 1); ic:SetSize(25, 25) end)
        local function Off() edge:SetVertexColor(1, 0.76, 0.82, 0.55); ic:SetSize(21, 21) end
        b:HookScript("OnLeave", Off); b:HookScript("OnHide", Off)
        b:HookScript("PreClick", function() tip.pick = { L("바닥 징표"), { 1, 0.76, 0.82 }, nil, i } end)
    end
    -- 가운데 토끼 = 바닥 징표 모두 지우기
    local mid = CreateFrame("Button", "LeelUI_PingClear", ring, "SecureActionButtonTemplate")
    mid:SetSize(52, 52); mid:SetPoint("CENTER"); mid:RegisterForClicks("LeftButtonUp"); mid:SetAttribute("useOnKeyDown", false)
    mid:SetAttribute("type", "worldmarker"); mid:SetAttribute("action", "clear")
    SecureHandlerWrapScript(mid, "OnClick", shade, [[ return nil, "done" ]], [[ owner:Hide() ]])
    local face = Disc(mid, 52, "BACKGROUND"); face:SetVertexColor(1, 0.76, 0.82, 1)
    local bun = mid:CreateTexture(nil, "ARTWORK"); bun:SetTexture(M .. "bunny"); bun:SetSize(42, 42); bun:SetPoint("CENTER")
    local say = ring:CreateFontString(nil, "OVERLAY"); say:SetFont(ns.FONT, 13, "OUTLINE"); say:SetPoint("TOP", ring, "BOTTOM", 0, -4); say:SetTextColor(1, 0.85, 0.89)
    mid:HookScript("OnEnter", function() face:SetVertexColor(1, 0.60, 0.70, 1); say:SetText(L("바닥 징표 모두 지우기")) end)
    mid:HookScript("OnLeave", function() face:SetVertexColor(1, 0.76, 0.82, 1); say:SetText("") end)
    ring:HookScript("OnShow", function()
        face:SetVertexColor(1, 0.76, 0.82, 1); say:SetText("")
        if GetCVarBool and GetCVarBool("enablePings") == false then say:SetText(L("게임 설정에서 핑이 꺼져 있어요")) end
    end)

    -- 바퀴를 여는 단추 (키로 눌려요)
    key = CreateFrame("Button", "LeelUI_PingKey", UIParent, "SecureHandlerClickTemplate")
    key:RegisterForClicks("AnyDown")
    key:SetFrameRef("shade", shade); key:SetFrameRef("ring", ring); key:SetFrameRef("catch", catch)
    key:SetAttribute("_onclick", [[
        local s, r, c = self:GetFrameRef("shade"), self:GetFrameRef("ring"), self:GetFrameRef("catch")
        if c:IsShown() then c:Hide() return end
        if s:IsShown() then s:Hide() return end
        s:Show()
        r:ClearAllPoints(); r:SetPoint("CENTER", "$cursor")
    ]])

    -- 고른 것이 마우스를 따라다녀요
    tip = CreateFrame("Frame", nil, UIParent); tip:SetFrameStrata("TOOLTIP"); tip:SetSize(30, 30); tip:Hide()
    tip.b = Disc(tip, 30, "BACKGROUND"); tip.f = Disc(tip, 26, "BACKGROUND", 1); tip.f:SetVertexColor(0.12, 0.085, 0.10, 1)
    tip.i = tip:CreateTexture(nil, "ARTWORK"); tip.i:SetSize(18, 18); tip.i:SetPoint("CENTER")
    tip.t = tip:CreateFontString(nil, "OVERLAY"); tip.t:SetFont(ns.FONT, 13, "OUTLINE"); tip.t:SetPoint("LEFT", tip, "RIGHT", 5, 0); tip.t:SetJustifyH("LEFT")
    local function Follow()
        local x, y = GetCursorPosition(); local s = tip:GetEffectiveScale()
        tip:ClearAllPoints(); tip:SetPoint("LEFT", UIParent, "BOTTOMLEFT", x / s + 20, y / s - 14)
    end
    tip:SetScript("OnUpdate", Follow)
    catch:HookScript("OnShow", function()
        local p = tip.pick; if not p then return end
        tip.b:SetVertexColor(p[2][1], p[2][2], p[2][3], 1)
        tip.i:SetTexCoord(0, 1, 0, 1); tip.i:SetVertexColor(1, 1, 1, 1)
        if p[4] then tip.i:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. p[4])
        elseif not PingArt(tip.i, p[3]) then tip.i:SetTexture(M .. "circle"); tip.i:SetVertexColor(p[2][1], p[2][2], p[2][3], 1) end
        tip.t:SetText(p[1] .. "\n|cffe9dce1" .. L("바닥을 클릭 · 오른쪽 클릭 = 취소") .. "|r")
        Follow(); tip:Show()
    end)
    catch:HookScript("OnHide", function() tip:Hide() end)
end

-- 키 걸기 (저장되는 게임 단축키는 안 건드려요 · 이미 다른 데 쓰는 키면 비켜요)
local function Free(k) local a = GetBindingAction and GetBindingAction(k); return not a or a == "" end
local function Apply()
    if InCombatLockdown() then owner:RegisterEvent("PLAYER_REGEN_ENABLED") return end
    ClearOverrideBindings(owner)
    local db = DB()
    if db.pingWheel ~= false then
        Build()
        local k = db.pingKey or WHEELKEY
        if k ~= "" and (db.pingKey or Free(k)) then SetOverrideBindingClick(owner, false, k, "LeelUI_PingKey", "LeftButton") end
    end
    if db.pingAlt ~= false and Free("ALT-BUTTON1") then SetOverrideBinding(owner, false, "ALT-BUTTON1", "TOGGLEPINGLISTENER") end
end
ns.PingApply = Apply
function ns.PingKey() return DB().pingKey or WHEELKEY end
function ns.PingSetKey(k)
    if InCombatLockdown() then ns.Print(L("전투 중에는 단축키를 바꿀 수 없어요.")) return end
    if ns.db then ns.db.pingKey = k or "" end
    Apply()
end
owner:RegisterEvent("PLAYER_ENTERING_WORLD"); owner:RegisterEvent("UPDATE_BINDINGS")
owner:SetScript("OnEvent", function(_, ev)
    if ev == "PLAYER_REGEN_ENABLED" then owner:UnregisterEvent(ev) end
    if not ns.db then return end
    if ev == "UPDATE_BINDINGS" then          -- 우리가 걸 때도 불려요: 한 프레임에 한 번만
        if owner.wait or owner.mine then return end
        owner.wait = true
        C_Timer.After(0.2, function() owner.wait = nil; owner.mine = true; pcall(Apply); C_Timer.After(0.1, function() owner.mine = nil end) end)
        return
    end
    owner.mine = true; local ok, err = pcall(Apply)
    C_Timer.After(0.3, function() owner.mine = nil end)
    if not ok and geterrorhandler then geterrorhandler()(err) end
end)

-- LeelUI / Minimap.lua
-- 미니맵 아이콘: 표준 LibDataBroker + LibDBIcon 사용
-- (Leatrix Plus 등 미니맵 정리 애드온이 정상 버튼으로 인식)

local ADDON, ns = ...
local C = ns.C

local NAME        = "LeelUI"
local ICON        = ns.MEDIA .. "icon"
local ICON_ACTIVE = ns.MEDIA .. "icon_active"

ns.VERSION = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)(ADDON, "Version") or ""

local LDB  = LibStub("LibDataBroker-1.1", true)
local Icon = LibStub("LibDBIcon-1.0", true)
local obj

local function Tooltip(tt)
    tt:AddDoubleLine("르엘 UI", ns.VERSION, C.acc[1], C.acc[2], C.acc[3], C.tx2[1], C.tx2[2], C.tx2[3])
    tt:AddLine(" ")
    tt:AddDoubleLine("|cffffe08a좌클릭|r", "르엘 허브", 1, 1, 1, 1, 1, 1)
    tt:AddDoubleLine("|cffffe08a우클릭|r", ns.moving and "이동 모드 끄기" or "이동 모드 켜기", 1, 1, 1, 1, 1, 1)
    local on = ns.GatherModeOn and ns.GatherModeOn()
    tt:AddDoubleLine("|cffffe08aShift+좌클릭|r", on and "채집 · 채광 모드 끄기" or "채집 · 채광 모드 켜기", 1, 1, 1, 0.5, 0.88, 0.48)
    if _G.LeelMap_Stage then ns.TDbl(tt, "|cffffe08aCtrl+좌클릭|r", "던전 지도 창", 1, 1, 1, 0.55, 1, 0.83) end
    if not ns.db.minimap.lock then
        tt:AddDoubleLine("|cffffe08a드래그|r", "아이콘 옮기기", 1, 1, 1, 1, 1, 1)
    end
    -- 르엘 단독 애드온 (Leel Spot 등): 르엘 UI가 켜져 있으면 따로 단추를 안 만들고 여기 · 허브에 들어와요
    local LL = LibStub and LibStub("LeelLauncher-1.0", true)
    if LL and type(LL.entries) == "table" and #LL.entries > 0 then
        tt:AddLine(" ")
        ns.TAdd(tt, "단독 애드온 · 허브에서 설정", C.tx2[1], C.tx2[2], C.tx2[3])
        for _, e in ipairs(LL.entries) do
            local st
            if type(e.state) == "function" then
                local ok, v = pcall(e.state)
                if ok then st = v end
            end
            local right = (st == nil) and "" or (st and "|cff8fe0a0켜짐|r" or "|cff9c8e8a꺼짐|r")
            ns.TDbl(tt, "  " .. tostring(e.title or e.id), right, C.acc[1], C.acc[2], C.acc[3], 1, 1, 1)
        end
    end
    if InCombatLockdown() then
        tt:AddLine(" ")
        tt:AddLine("전투 중에는 이동할 수 없어요", C.tx2[1], C.tx2[2], C.tx2[3])
    end
end

function ns:CreateMinimapButton()
    if obj or not (LDB and Icon) then return end

    obj = LDB:NewDataObject(NAME, {
        type  = "launcher",
        label = "르엘 UI",
        icon  = ICON,
        OnClick = function(_, button)
            if button == "LeftButton" and IsShiftKeyDown() and ns.GatherMode then
                ns.GatherMode()
            elseif button == "LeftButton" and IsControlKeyDown() and _G.LeelMap_Stage then
                _G.LeelMap_Stage()
            elseif button == "RightButton" then
                ns:ToggleMoveMode()
            else
                ns:ToggleHub()
            end
        end,
        OnTooltipShow = Tooltip,
    })

    Icon:Register(NAME, obj, ns.db.minimap)
    ns:RegisterCompartment()

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function() ns:UpdateMinimapButton() end)
    ns:UpdateMinimapButton()
end

-- 상태: 평소 / 이동 모드(반전 그림) / 전투 중(회색)
function ns:UpdateMinimapButton()
    if not obj then return end
    obj.icon = ns.moving and ICON_ACTIVE or ICON
    local b = Icon:GetMinimapButton(NAME)
    if b and b.icon then
        b.icon:SetDesaturated(InCombatLockdown() and not ns.moving)
    end
end

function ns:SetMinimapShown(show)
    ns.db.minimap.hide = not show
    if not obj then return end
    if show then Icon:Show(NAME) else Icon:Hide(NAME) end
end

function ns:SetMinimapLocked(lock)
    ns.db.minimap.lock = lock
    if not obj then return end
    if lock then Icon:Lock(NAME) else Icon:Unlock(NAME) end
end

----------------------------------------------------------------------
-- 애드온 모음 목록 (미니맵 옆) — 아이콘을 숨겨도 여기서 열 수 있게
----------------------------------------------------------------------
-- 애드온 목록에서 르엘 줄을 맨 위로 묶고, 아래 애드온과 사이에 머리글 (게임이 지원할 때만)
function ns:CompartmentLeelFirst()
    local cf = AddonCompartmentFrame
    local list = cf and cf.registeredAddons
    if type(list) ~= "table" then return end
    local L = ns.L or function(s) return s end
    local leel, rest = {}, {}
    for _, d in ipairs(list) do
        local t = type(d) == "table" and d.text
        if d.leelHead then
            -- 예전에 넣은 머리글은 버리고 다시
        elseif type(t) == "string" and (t:find(L("르엘 허브"), 1, true) or t:find(L("르엘 던전"), 1, true)
            or t:find("^" .. L("르엘") .. " ") or t:find("^르엘 ") or t:find("^Leel ")) then   -- 단독판 (르엘 프레임 · 르엘 주사위 …)도 르엘 묶음에
            leel[#leel + 1] = d
        else
            rest[#rest + 1] = d
        end
    end
    table.sort(leel, function(a, b) return (a.text:find(L("르엘 허브"), 1, true) and 0 or 1) < (b.text:find(L("르엘 허브"), 1, true) and 0 or 1) end)
    wipe(list)
    local function Head(text) return { text = text, isTitle = true, notCheckable = true, notClickable = true, leelHead = true, func = function() end } end
    list[#list + 1] = Head("|cfff29fb8" .. L("르엘") .. "|r")
    for _, d in ipairs(leel) do list[#list + 1] = d end
    if #rest > 0 then
        list[#list + 1] = Head("|cff8a8a8a" .. L("다른 애드온") .. "|r")
        for _, d in ipairs(rest) do list[#list + 1] = d end
    end
    if cf.UpdateDisplay then pcall(cf.UpdateDisplay, cf) end
end
-- 르엘보다 늦게 등록한 애드온도 아래 묶음으로 (목록을 열 때마다 다시 정리)
do
    local hooked
    function ns:HookCompartment()
        local cf = AddonCompartmentFrame
        if hooked or not (cf and cf.RegisterAddon) then return end
        hooked = true
        hooksecurefunc(cf, "RegisterAddon", function() C_Timer.After(0, function() ns:CompartmentLeelFirst() end) end)
    end
end

function ns:RegisterCompartment()
    if ns.compartment or not (AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon) then return end
    ns.compartment = true
    local L = ns.L or function(s) return s end
    local mine = {}
    pcall(AddonCompartmentFrame.RegisterAddon, AddonCompartmentFrame, {
        text = L("르엘 허브"),
        icon = ICON,
        notCheckable = true,
        registerForAnyClick = true,
        func = function(_, data)
            if data and data.buttonName == "RightButton" then
                ns:ToggleMoveMode()
            else
                ns:ToggleHub()
            end
        end,
        funcOnEnter = function(button)
            GameTooltip:SetOwner(button, "ANCHOR_LEFT")
            Tooltip(GameTooltip)
            GameTooltip:Show()
        end,
        funcOnLeave = function() GameTooltip:Hide() end,
    })
    -- 선입 보드 · 파티 찾기: 같은 목록에 따로 한 줄씩
    local function Add(text, tex, tip, run)
        pcall(AddonCompartmentFrame.RegisterAddon, AddonCompartmentFrame, {
            text = text, icon = ns.MEDIA .. tex, notCheckable = true, registerForAnyClick = true,
            func = function() run() end,
            funcOnEnter = function(button)
                GameTooltip:SetOwner(button, "ANCHOR_LEFT"); GameTooltip:SetText(text, 1, 1, 1)
                GameTooltip:AddLine(tip, 0.8, 0.75, 0.73, true); GameTooltip:Show()
            end,
            funcOnLeave = function() GameTooltip:Hide() end,
        })
    end
    -- M1: 르엘 묶음 (허브 · 던전)을 목록 맨 위에 · 파티 찾기는 르엘 던전 안으로 들어가서 뺐어요 (2026-12)
    Add(L("르엘 던전"), "hb_dungeon", L("파티 찾기 · 선입 · 우두머리 드랍 · 내 BiS를 한 창에서"), function() if ns.DungeonToggle then ns.DungeonToggle() end end)
    -- 던전 지도 창 (통합 지도 또는 단독 Leel Dungeon Map): 지도가 르엘 UI 보다 늦게 불려서 접속 뒤에 넣어요
    C_Timer.After(2, function()
        if not (_G.LeelMap_Stage or _G.LeelDungeonMap_Toggle) then return end
        local text = L("르엘 던전 지도")
        pcall(AddonCompartmentFrame.RegisterAddon, AddonCompartmentFrame, {
            text = text, icon = ns.MEDIA .. "hb_dmap", notCheckable = true, registerForAnyClick = true,
            func = function(_, data)
                if data and data.buttonName == "RightButton" and IsInInstance and IsInInstance() and _G.LeelMap_OverBig then _G.LeelMap_OverBig() return end
                local open = _G.LeelMap_Stage or _G.LeelDungeonMap_Toggle; if open then open() end
            end,
            funcOnEnter = function(button)
                GameTooltip:SetOwner(button, "ANCHOR_LEFT"); GameTooltip:SetText(text, 1, 1, 1)
                GameTooltip:AddLine(L("입체 모형을 보며 길 · 층 · 건너뛸 우두머리 고르기"), 0.8, 0.75, 0.73, true)
                GameTooltip:AddLine(L("던전 안에서 오른쪽 클릭 = 화면 지도 크게 / 작게"), 0.55, 1, 0.83, true); GameTooltip:Show()
            end,
            funcOnLeave = function() GameTooltip:Hide() end,
        })
        ns:CompartmentLeelFirst()
    end)
    ns:CompartmentLeelFirst()
    ns:HookCompartment()
end

-- Leel Frame / Launcher.lua
-- 미니맵 단추 (LeelLauncher-1.0 · 르엘 단독판끼리 단추 하나): 왼쪽 = 창 · 오른쪽 = 프레임 · 밝기
--   르엘 UI(통합판)가 켜져 있으면 단추는 르엘 UI 쪽이 맡아요 → /lframe · /르엘프레임 으로 열어요

local ADDON, ns = ...
local MEDIA = ns.MEDIA

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    local db = ns.db; if not db then return end
    db.minimap = db.minimap or { hide = false, minimapPos = 200 }
    local LL = LibStub and LibStub("LeelLauncher-1.0", true)
    if not LL then return end
    LL:Register({
        id = "LeelFrame", title = "Leel Frame",
        icon = MEDIA .. "icon", groupIcon = MEDIA .. "leel", circle = MEDIA .. "circle", pill = MEDIA .. "pill22",
        db = db.minimap,
        T = function(s) return s end,
        desc = function() return "화질과 프레임 둘 다 잡는 그래픽 설정" end,
        wantButton = function() return db.button ~= false end,
        tipLeft = function() return "진단 · 점검표" end,
        tipRight = function() return "프레임 · 밝기" end,
        onLeft = function() ns.Toggle(1) end,
        onRight = function() ns.Toggle(3) end,
    })
end)

-- 애드온 목록 (미니맵 옆 네 칸 단추): 르엘 UI가 있든 없든 여기서 열 수 있게
--   르엘 UI가 있으면 「르엘」 묶음 안으로 들어가요 (이름이 「르엘 」으로 시작해서)
local cev = CreateFrame("Frame")
cev:RegisterEvent("PLAYER_LOGIN")
cev:SetScript("OnEvent", function()
    local cf = AddonCompartmentFrame
    if not (cf and cf.RegisterAddon) then return end
    pcall(cf.RegisterAddon, cf, {
        text = "르엘 프레임", icon = MEDIA .. "icon", notCheckable = true, registerForAnyClick = true,
        func = function(_, data)
            if data and data.buttonName == "RightButton" then ns.Toggle(3) else ns.Toggle(1) end
        end,
        funcOnEnter = function(button)
            GameTooltip:SetOwner(button, "ANCHOR_LEFT"); GameTooltip:SetText("르엘 프레임", 0.95, 0.7, 0.76)
            GameTooltip:AddLine("화질과 프레임 둘 다 잡는 그래픽 설정", 1, 1, 1, true)
            GameTooltip:AddLine("왼쪽 클릭: 진단 · 점검표   오른쪽 클릭: 프레임 · 밝기", 0.8, 0.75, 0.73, true)
            GameTooltip:Show()
        end,
        funcOnLeave = function() GameTooltip:Hide() end,
    })
end)

-- Leel Frame / Compat.lua
-- 공용 부품: 경로 · 글꼴 · 저장 · 알림 · CVar 읽기/쓰기

local ADDON, ns = ...
local G = _G.LeelUI          -- 르엘 UI가 있으면 글꼴을 따라가요

ns.OFF = false
ns.LeelUIOn = G ~= nil
ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\media\\"
ns.WHITE = "Interface\\Buttons\\WHITE8X8"
ns.FONT = (G and G.FONT) or STANDARD_TEXT_FONT or "Fonts\\2002.TTF"
ns.NUM = ns.MEDIA .. "BarlowCondensed-ExtraBoldItalic.ttf"
ns.NUM_B = ns.NUM
if G and G.TrackText then ns.TrackText = function(...) return G.TrackText(...) end end
ns.L = function(s) return s end

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cfff2b3c2[르엘 프레임]|r " .. tostring(msg))
end

-- CVar: 없는 이름이면 nil
function ns.Get(cvar)
    local f = (C_CVar and C_CVar.GetCVar) or GetCVar
    local ok, v = pcall(f, cvar)
    if ok then return v end
end
function ns.GetNum(cvar) return tonumber(ns.Get(cvar)) end
function ns.Default(cvar)
    local f = (C_CVar and C_CVar.GetCVarDefault) or GetCVarDefault
    if not f then return nil end
    local ok, v = pcall(f, cvar)
    if ok then return tonumber(v) end
end
function ns.Set(cvar, v)
    if ns.Get(cvar) == nil then return false end
    local f = (C_CVar and C_CVar.SetCVar) or SetCVar
    local ok = pcall(f, cvar, tostring(v))
    return ok
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(self, _, name)
    if name ~= ADDON then return end
    self:UnregisterEvent("ADDON_LOADED")
    LeelFrameDB = LeelFrameDB or {}
    ns.db = LeelFrameDB
    ns.db.diag = ns.db.diag or {}
    if ns.OnDB then ns.OnDB() end
end)

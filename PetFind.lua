-- LeelUI / PetFind.lua
-- 소환수 머리 위 얼굴 표시: 아래를 콕 가리키는 물방울 핀 속 얼굴 + 옆에 칼(공격 중) · 방패(맞는 중) (풀 · 벽에 가려도 보여요)
--   게임의 "소환수 이름표" 자리를 빌려 써요 · 화면 밖이거나 너무 멀면 이름표가 없어서 안 보여요
--   던전 안은 게임이 아군 이름표를 잠가서 핀을 못 붙여요 (시험으로 확인) → 게임이 직접 그리는 작은 체력 바를 켜요

local _, ns = ...
local M = ns.MEDIA
-- 앞의 것(Minions)을 바꾸면 게임이 나머지 셋도 따라 바꿔요 → 순서대로 다뤄야 해요
local CV = { "nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyPlayerPets",
    "nameplateShowFriendlyPlayerGuardians", "nameplateShowFriendlyPlayerTotems" }
local USE = { "1", "1", "0", "0" }   -- 펫만 켜고 수호물 · 토템은 꺼 둬요
local plates = {}      -- [unit] = 르엘이 손댄 이름표
local mine             -- 내 소환수 이름표에 붙은 표시

local function Yes(fn, ...)
    local ok, v = pcall(fn, ...)
    return ok and not ns.IsSecret(v) and v and true or false
end
local function CVar(k) local ok, v = pcall(GetCVar, k); return ok and v or nil end

-- 처음 값: HUD 모양이 "빛 한 줄" 이면 켜짐
function ns.PetFindOn()
    local v = ns.db and ns.db.petFind
    if v == nil then return ns.db ~= nil and ns.db.hudShape == "line" end
    return v
end
local function PetClass()
    local _, c = UnitClass("player")
    return c == "HUNTER" or c == "WARLOCK"
end
local function Want() return ns.PetFindOn() and PetClass() and (ns.petFindTry or not Yes(IsInInstance)) end
-- 던전 · 공격대 안: 게임 이름표를 "간단히"(이름 없이 작은 바)로 켜요 · 게임이 그려서 남의 소환수도 같이 떠요
local function WantIn()
    if Want() or not ns.PetFindOn() or not PetClass() or ns.db.petFindInst == false then return false end
    local ok, inst, typ = pcall(IsInInstance)
    return ok and inst and (typ == "party" or typ == "raid" or typ == "scenario") and true or false
end
local SIMP, MINION = "nameplateSimplifiedTypes", 1
local function Simple(on)
    local g, st = C_CVar and C_CVar.GetCVarBitfield, C_CVar and C_CVar.SetCVarBitfield
    if not (g and st) then return end
    local db = ns.db
    if on then
        local ok, cur = pcall(g, SIMP, MINION)
        if not ok then return end
        if db.petFindSimp == nil then db.petFindSimp = cur and true or false end
        if not cur then pcall(st, SIMP, MINION, true) end
    elseif db.petFindSimp ~= nil then
        pcall(st, SIMP, MINION, db.petFindSimp); db.petFindSimp = nil
    end
end

-- 게임 설정: 소환수 이름표만 켜요 · 끄면 원래 값으로
local function CVars()
    local db = ns.db
    if not db then return end
    local sv = db.petFindSaved
    if sv and db.petFindSavedV ~= 2 then   -- 1.3.115 는 켠 뒤의 값을 원래 값으로 잘못 적었어요 → 맨 앞 것의 값이 진짜
        for i = 2, #CV do sv[CV[i]] = sv[CV[1]] end
        db.petFindSavedV = 2
    end
    Simple(WantIn())
    if Want() or WantIn() then
        if not sv then
            sv = {}
            for _, k in ipairs(CV) do sv[k] = CVar(k) end   -- 하나라도 바꾸기 전에 모두 적어 둬요
            if sv[CV[1]] == "1" and sv[CV[2]] == "1" and sv[CV[3]] == "0" and sv[CV[4]] == "0" then
                for _, k in ipairs(CV) do sv[k] = "0" end   -- 다른 PC 의 르엘이 켜 둔 값이 서버로 넘어온 것
            end
            db.petFindSaved, db.petFindSavedV = sv, 2
        end
        for i, k in ipairs(CV) do
            local cur = CVar(k)
            if cur ~= nil and cur ~= USE[i] then pcall(SetCVar, k, USE[i]) end
        end
    elseif sv then
        for _, k in ipairs(CV) do if sv[k] ~= nil then pcall(SetCVar, k, sv[k]) end end
        db.petFindSaved, db.petFindSavedV = nil, nil
    elseif ns.NPFriendNamesOn and ns.NPFriendNamesOn() then
        -- 아군 이름을 르엘이 그리는 중: 필드에선 토템 · 소환수 바를 르엘이 숨기지만, 던전 안은 게임이 잠가서 못 숨겨요
        --   → 게임 설정에서 꺼요 (던전에서 주술사 토템마다 큰 바가 뜨던 일 · 2026-12-30) · 원래 값은 적어 뒀다가 모드를 바꾸면 돌려놔요
        local on = false
        for _, k in ipairs(CV) do if CVar(k) == "1" then on = true end end
        if on then
            if not db.petFriendWas then db.petFriendWas = {}; for _, k in ipairs(CV) do db.petFriendWas[k] = CVar(k) end end
            for _, k in ipairs(CV) do if CVar(k) ~= nil then pcall(SetCVar, k, "0") end end
        end
    elseif db.petFriendWas then
        for _, k in ipairs(CV) do if db.petFriendWas[k] ~= nil then pcall(SetCVar, k, db.petFriendWas[k]) end end
        db.petFriendWas = nil
    else
        -- 이 PC 에선 켠 적이 없는데 켜져 있음 = 다른 PC 의 르엘이 켠 값이 서버로 넘어온 것 (소환수 없는 캐릭터에서 남의 소환수가 다 떴어요) → 끄기
        for i, k in ipairs(CV) do if CVar(k) ~= USE[i] then return end end
        for _, k in ipairs(CV) do pcall(SetCVar, k, "0") end
    end
end

-- 싸울 때: 적 이름표와 겹치지 않게 핀이 위로 올라가고, 소환수 자리까지 빛 줄이 이어져요
--   (이름표끼리 겹쳤는지는 재지 않아요 · 소환수가 전투 중이면 올라가요)
local LIFT = 90
local function Place(f)
    local y = f.y
    f.pin:SetPoint("BOTTOM", f, "BOTTOM", 0, y)
    local a = math.min(1, y / 40)
    f.cord:SetShown(y > 1); f.cord:SetHeight(math.max(1, y)); f.cord:SetAlpha(a)
end
local function Slide(f, dt)
    local want = 0
    if f.up or (f.hold and GetTime() < f.hold) then want = LIFT * 100 / f.pct end   -- 핀 크기를 바꿔도 올라가는 높이는 같게
    if f.y == want then
        if not f.hold or GetTime() >= f.hold then f.hold = nil; f:SetScript("OnUpdate", nil) end
        return
    end
    f.y = f.y + (want - f.y) * math.min(1, dt * 12)
    if math.abs(want - f.y) < 0.4 then f.y = want end
    Place(f)
end
local function Lift(f, up)
    up = up and true or false
    if f.up and not up then f.hold = GetTime() + 0.8 end   -- 몹을 바꿀 때 오르락내리락하지 않게
    f.up = up
    f:SetScript("OnUpdate", Slide)
end

-- 빛 줄 (적 바 뒤로 지나가요): 옅은 줄 위로 빛 하나가 꼬리를 끌며 내려가고, 닿으면 소환수 자리가 반짝여요
local RUN = 1.33
local function Flow(cd, dt)
    cd.t = (cd.t + dt / RUN) % 1
    local u, h = cd.t, cd:GetHeight() or 1
    local e = u * u * (3 - 2 * u) * 1.15
    local y = math.min(1, e) * h                       -- 위에서부터 내려온 거리
    local on = math.min(1, u * 8)
    cd.bead:SetPoint("CENTER", cd, "TOP", 0, -y); cd.bead:SetAlpha(on)
    local len = math.max(0.5, math.min(26, y))
    for _, t in ipairs(cd.tail) do t:SetHeight(len); t:SetPoint("BOTTOM", cd, "TOP", 0, -y); t:SetAlpha(on) end
    local hit = e > 1 and (e - 1) / 0.15 or math.max(0, 1 - u / 0.3)   -- 닿을 때 밝아지고 천천히 사그라들어요
    cd.dot:SetAlpha(0.45 + 0.55 * hit); cd.dot:SetSize(17 + 11 * hit, 17 + 11 * hit)
end
local function Cord(f)
    local cd = CreateFrame("Frame", nil, f); cd:SetSize(8, 1); cd:SetPoint("BOTTOM"); cd:Hide()
    cd.t, cd.tail = 0, {}
    local function Bar(w, al)
        local t = cd:CreateTexture(nil, "BACKGROUND"); t:SetTexture(ns.WHITE); t:SetVertexColor(0.62, 1, 0.83, al)
        t:SetWidth(w); t:SetPoint("TOP"); t:SetPoint("BOTTOM")
    end
    Bar(3.2, 0.10); Bar(1.1, 0.38)
    local function Tail(w, r, g, b, al)
        local t = cd:CreateTexture(nil, "ARTWORK"); t:SetTexture(ns.WHITE); t:SetWidth(w)
        if not (CreateColor and pcall(t.SetGradient, t, "VERTICAL", CreateColor(r, g, b, al), CreateColor(r, g, b, 0))) then t:SetVertexColor(r, g, b, al * 0.5) end
        cd.tail[#cd.tail + 1] = t
    end
    Tail(4.6, 0.43, 1, 0.75, 0.30); Tail(1.9, 0.80, 1, 0.92, 0.95)
    local function Glow(sz)
        local t = cd:CreateTexture(nil, "OVERLAY"); t:SetTexture(M .. "soft_glow"); t:SetBlendMode("ADD")
        t:SetVertexColor(0.55, 1, 0.80, 1); t:SetSize(sz, sz); return t
    end
    cd.bead = Glow(17)
    cd.dot = Glow(17); cd.dot:SetPoint("CENTER", cd, "BOTTOM")
    cd:SetScript("OnShow", function(self) self.t = 0; Flow(self, 0) end)
    cd:SetScript("OnUpdate", Flow)
    return cd
end

local function Build(plate)
    local f = CreateFrame("Frame", nil, plate); f.isLeel = true
    f:SetSize(38, 49); f:SetPoint("BOTTOM", plate, "CENTER", 0, -6)
    pcall(f.SetIgnoreParentScale, f, true); pcall(f.SetIgnoreParentAlpha, f, true)
    f.y, f.pct = 0, 100
    f.cord = Cord(f)
    -- 핀
    local p = CreateFrame("Frame", nil, f); p:SetSize(38, 49); p:SetPoint("BOTTOM"); f.pin = p
    p:SetFrameLevel(math.min(9000, plate:GetFrameLevel() + 100))   -- 다른 이름표보다 앞에
    local sh = p:CreateTexture(nil, "BACKGROUND")
    sh:SetTexture(M .. "soft_glow"); sh:SetVertexColor(0, 0, 0, 0.5); sh:SetSize(92, 92)
    f.face = p:CreateTexture(nil, "ARTWORK"); f.face:SetSize(35, 35); f.face:SetPoint("TOP", 0, 0)
    sh:SetPoint("CENTER", f.face)
    local mk = p:CreateMaskTexture()
    mk:SetTexture(M .. "circle", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); mk:SetAllPoints(f.face)
    f.face:AddMaskTexture(mk)
    f.ring = p:CreateTexture(nil, "OVERLAY"); f.ring:SetTexture(M .. "pet_pin")   -- 끝이 소환수 쪽을 가리켜요
    f.ring:SetSize(80, 80); f.ring:SetPoint("CENTER", f.face, 0, -6.25)
    -- 하는 일: 얼굴 오른쪽 아래에 칼 = 공격 중 · 방패 = 맞는 중 (쉴 땐 없음)
    local a = CreateFrame("Frame", nil, p); a:SetSize(21, 21); a:SetPoint("CENTER", f.face, "BOTTOMRIGHT", 0, 5)
    a:SetFrameLevel(p:GetFrameLevel() + 6)
    local d = a:CreateTexture(nil, "BACKGROUND"); d:SetTexture(M .. "soft_glow"); d:SetVertexColor(0, 0, 0, 0.9); d:SetSize(34, 34); d:SetPoint("CENTER")
    a.pic = a:CreateTexture(nil, "OVERLAY"); a.pic:SetAllPoints()
    a.pic:SetVertexColor(0.70, 1, 0.87)
    a:Hide(); f.act = a
    plate.leelPF = f
    return f
end

local function Act(f)
    local pic
    if not Yes(UnitIsDead, "pet") then
        local ok, st = pcall(UnitThreatSituation, "pet")
        if ok and not ns.IsSecret(st) and type(st) == "number" and st >= 2 then pic = "pet_def"
        elseif Yes(UnitAffectingCombat, "pet") then pic = "pet_atk" end
    end
    if pic and f.act.now ~= pic then f.act.now = pic; f.act.pic:SetTexture(M .. pic) end
    f.act:SetShown(pic ~= nil)
    Lift(f, pic ~= nil)
end
local function Paint(f)
    f.pct = math.max(60, math.min(200, tonumber(ns.db.petFindScale) or 100))
    f:SetScale((UIParent:GetScale() or 1) * f.pct / 100)
    pcall(SetPortraitTexture, f.face, "pet")
    f:SetAlpha(Yes(UnitIsDead, "pet") and 0.5 or 1)
    Act(f)
end

local function Free(unit)
    local p = plates[unit]
    if not p then return end
    plates[unit] = nil; p.leelPFOn = nil
    if p.leelPF then p.leelPF:Hide(); if mine == p.leelPF then mine = nil end end
    if ns.NPBlizzAlpha then ns.NPBlizzAlpha(p, 1) end
end

local function IsMine(plate, unit)
    local ok, v = pcall(UnitIsUnit, unit, "pet")
    if ok and not ns.IsSecret(v) then return v and true or false end
    local ok2, p = pcall(C_NamePlate.GetNamePlateForUnit, "pet")
    return ok2 and p ~= nil and p == plate
end

-- 이름표가 뜰 때: 내 소환수면 얼굴을 붙이고, 이 기능 때문에 같이 뜬 남의 소환수 이름표는 숨겨요
--   처리했으면 true (Nameplates.lua 가 더 손대지 않아요)
function ns.PetFindPlate(plate, unit)
    if not (ns.db and ns.db.petFindSaved and Want()) then return false end
    if Yes(UnitIsPlayer, unit) or not Yes(UnitPlayerControlled, unit) or Yes(UnitCanAttack, "player", unit) then return false end
    local me = IsMine(plate, unit)
    plates[unit] = plate; plate.leelPFOn = true
    if ns.NPBlizzAlpha then ns.NPBlizzAlpha(plate, 0) end
    if me then
        mine = plate.leelPF or Build(plate)
        local f = mine
        f.hold, f.up = nil, false
        Paint(f); f.y = f.up and LIFT * 100 / f.pct or 0; Place(f)   -- 새로 뜰 땐 미끄러지지 않고 바로 제자리에
        f:Show()
    elseif plate.leelPF then plate.leelPF:Hide() end
    return true
end

local function Scan()
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
        local u = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        if u then ns.PetFindPlate(plate, u) end
    end
end
function ns.PetFindApply()
    ns:RunOutOfCombat("petFind", function()
        CVars()
        if not Want() then
            local t = {}
            for u in pairs(plates) do t[#t + 1] = u end
            for _, u in ipairs(t) do Free(u) end
        end
        Scan()
    end)
end
function ns.SetPetFindInst(v) ns.db.petFindInst = v and true or false; ns.PetFindApply() end
function ns.SetPetFind(v) ns.db.petFind = v and true or false; ns.PetFindApply() end
function ns.SetPetFindScale(v) ns.db.petFindScale = v; if mine then Paint(mine) end end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do pcall(ev.RegisterEvent, ev, e) end
for _, e in ipairs({ "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED", "UNIT_FLAGS", "UNIT_THREAT_SITUATION_UPDATE" }) do pcall(ev.RegisterUnitEvent, ev, e, "pet") end
pcall(ev.RegisterUnitEvent, ev, "UNIT_PET", "player")
ev:SetScript("OnEvent", function(_, e, unit)
    if not ns.db then return end
    if e == "NAME_PLATE_UNIT_ADDED" then
        local plate = C_NamePlate.GetNamePlateForUnit(unit)
        if plate then ns.PetFindPlate(plate, unit) end
    elseif e == "NAME_PLATE_UNIT_REMOVED" then Free(unit)
    elseif e == "PLAYER_ENTERING_WORLD" then C_Timer.After(1.5, ns.PetFindApply)
    elseif e == "UNIT_PET" then C_Timer.After(0.3, Scan)
    elseif mine then
        if e == "UNIT_PORTRAIT_UPDATE" or e == "UNIT_MODEL_CHANGED" or e == "UNIT_FLAGS" then Paint(mine)
        else Act(mine) end
    end
end)

-- /르엘펫찾기 : 안 보일 때 점검
SLASH_LEELPETFIND1 = "/르엘펫찾기"
SlashCmdList.LEELPETFIND = function(msg)
    -- 던전 시험: 이번 접속 동안만 던전 안에서도 켜 보고, 내 소환수 이름표에 붙일 수 있는지 봐요 (/reload 하면 원래대로)
    if msg and msg:find("던전") then
        if InCombatLockdown() then print("|cfff2b3c2[펫 찾기]|r 전투가 끝난 뒤에 다시 쳐 주세요"); return end
        ns.petFindTry = true; ns.PetFindApply()
        print("|cfff2b3c2[펫 찾기]|r 던전 시험 중 · 소환수를 화면에 보이게 두고 3초만 기다려 주세요")
        C_Timer.After(3, function()
            local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, "pet")
            local ok2, q = pcall(C_NamePlate.GetNamePlateForUnit, "pet", true)
            print(("|cfff2b3c2[펫 찾기]|r 던전 안 %s · 설정 %s/%s · 쓸 수 있는 이름표 %s · 잠긴 이름표 %s · 핀 %s"):format(
                tostring(Yes(IsInInstance)), tostring(CVar(CV[1])), tostring(CVar(CV[2])), tostring(ok and p ~= nil),
                tostring(ok2 and q ~= nil and not (ok and p ~= nil)), tostring(mine ~= nil and mine:IsShown())))
        end)
        return
    end
    local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, "pet")
    print(("|cfff2b3c2[펫 찾기]|r 켬 %s · 던전 안 %s · 아군 이름표 %s · 소환수 설정 %s/%s · 소환수 있음 %s · 이름표 %s · 얼굴 %s"):format(
        tostring(ns.PetFindOn()), tostring(Yes(IsInInstance)), tostring(CVar("nameplateShowFriendlyPlayers")),
        tostring(CVar(CV[1])), tostring(CVar(CV[2])), tostring(Yes(UnitExists, "pet")),
        tostring(ok and p ~= nil), tostring(mine ~= nil and mine:IsShown())))
end

-- Leel Map / Dungeon.lua
-- 던전 경로 지도 (B안): 던전 안에서 M → 르엘 지도 위에 그 던전 지도 + 분홍 경로 선 · 방향 화살표
--   · 우두머리 순서 번호 (잡으면 ✓ · 다음 차례는 반짝) · 위에 "다음" 알약 · 번호에 마우스 = 한국어 메모
--   · 층 단추 · 계단(↓↑) 누르면 그 층으로 · 게임이 알려주는 방 이름으로 "여기" 표시
-- 데이터: DungeonData.lua (Forever Dungeon Routes 의 경로 데이터 · MIT)
-- 지도 그림은 게임 것: 고전 던전 = 지도 그림 12장, 포에버 새 던전 = 미니맵 그림 조각

local ADDON, ns = ...
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\media\\"
local NUM = MEDIA .. "BarlowCondensed-ExtraBoldItalic.ttf"
local MAP_W, MAP_H, TILE = 1002, 668, 256
local ACC = { 0.949, 0.702, 0.761 }
local INK = { 0.12, 0.08, 0.075 }

local function T(s) local L = _G.LeelUI; if L and L.L then return L.L(s) end return s end
local function IsKo() return (GetLocale and GetLocale() == "koKR") or (_G.LeelUI and _G.LeelUI.lang == "ko") end
local function Pick(ko, en) if IsKo() or not en or en == "" then return ko end return en end
local function FontOf() local L = _G.LeelUI; return (L and L.FONT) or STANDARD_TEXT_FONT end
local function MakeFS(parent, size, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFont(FontOf(), size, "")
    if color then fs:SetTextColor(color[1], color[2], color[3], color[4] or 1) end
    fs:SetShadowColor(0, 0, 0, 0.9); fs:SetShadowOffset(1, -1)
    return fs
end
local function DB()
    LeelMapDB = LeelMapDB or {}
    return LeelMapDB
end

----------------------------------------------------------------------
-- 지금 던전 · 층 찾기
----------------------------------------------------------------------
local D
local function Data() D = D or ns.DungeonData; return D end
local byKey = {}
local function Dungeon(key)
    if not next(byKey) and Data() then for _, d in ipairs(D.dungeons) do byKey[d.key] = d end end
    return byKey[key]
end
local function InList(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end

-- 방 이름 (게임이 알려주는 작은 지역 이름) → { 층, u, v }
local function RoomHere(key)
    local rooms = Data() and D.rooms[key]
    if not rooms then return end
    local names = { GetSubZoneText and GetSubZoneText(), GetMinimapZoneText and GetMinimapZoneText() }
    -- 띄어쓰기 · 대소문자 · 숫자 앞 공백이 자료와 달라도 맞춰요 ("메아리동굴" = "메아리 동굴", "제3 발굴지" = "제 3 발굴지")
    local function K(t) return (t:gsub("%s+", ""):lower()) end
    for _, nm in ipairs(names) do
        if type(nm) == "string" and nm ~= "" and not (issecretvalue and issecretvalue(nm)) then
            local kn = K(nm)
            for _, r in ipairs(rooms) do
                if r[1] == nm or r[2] == nm or K(r[1]) == kn or K(r[2]) == kn then return { floor = r[3], u = r[4], v = r[5], name = r[1] } end
            end
        end
    end
end

local ckT, ckV = 0, nil
local CurrentKeyRaw
-- 한 인스턴스에 날개가 여럿인데 게임이 지도 번호 · 지역 이름을 안 줄 때 (포에버 혈투의 전장):
--   ① 내가 고른 날개 (경로 지도 왼쪽 [동쪽 · 서쪽 · 북쪽]) ② 들어오기 직전 바깥 자리에서 가장 가까운 입구
local WINGX = {   -- 페랄라스 지도 좌표 (0~100) · 고르면 그 자리도 배워요
    diremaul_north = { { 62.5, 24.9 } },
    diremaul_west = { { 60.3, 30.2 } },
    diremaul_east = { { 64.8, 30.1 }, { 77.1, 36.9 } },
}
local function OutsideMark()
    if IsInInstance() then return end
    local mid = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not mid or (issecretvalue and issecretvalue(mid)) then return end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, mid, "player")
    if not ok or not pos then return end
    local okx, x, y = pcall(pos.GetXY, pos)
    if not okx or not x or (issecretvalue and (issecretvalue(x) or issecretvalue(y))) then return end
    local okn, mi = pcall(C_Map.GetMapInfo, mid)
    DB().lastOut = { name = okn and mi and mi.name or "", x = x * 100, y = y * 100, t = time() }
end
local function ByEntrance(cands)
    local lo = DB().lastOut
    -- 들어오기 직전(입장 2분 안)에 남긴 바깥 자리만 · 던전 안에서 오래 있어도 그대로 써요
    local et = DB().enterT
    if not lo or not et or (lo.t or 0) > et or (et - (lo.t or 0)) > 120 then return nil end
    if not (type(lo.name) == "string" and (lo.name:find("페랄라스", 1, true) or lo.name:find("Feralas", 1, true))) then return nil end
    local best, bd
    local learned = DB().wingSeen or {}
    for _, d in ipairs(cands) do
        local pts = {}
        for _, p in ipairs(WINGX[d.key] or {}) do pts[#pts + 1] = p end
        for _, p in ipairs(learned[d.key] or {}) do pts[#pts + 1] = p end
        for _, p in ipairs(pts) do
            local dd = (p[1] - lo.x) ^ 2 + (p[2] - lo.y) ^ 2
            if not bd or dd < bd then best, bd = d.key, dd end
        end
    end
    if bd and bd < 64 then return best end   -- 8칸 안쪽만
end
local function CurrentKey()
    -- 1초에 한 번만 다시 찾아요 (지도 열려 있는 동안 여러 곳에서 자주 불러요)
    local now = GetTime()
    if now - ckT < 1 then return ckV end
    ckT, ckV = now, CurrentKeyRaw()
    return ckV
end
function CurrentKeyRaw()
    if not Data() then return end
    local inInst, kind = IsInInstance()
    if not inInst or (kind ~= "party" and kind ~= "raid") then return end
    local iname, _, _, _, _, _, _, instID = GetInstanceInfo()
    if issecretvalue and issecretvalue(instID) then instID = nil end
    local cands = {}
    if instID then for _, d in ipairs(D.dungeons) do if d.inst == instID then cands[#cands + 1] = d end end end
    if #cands == 0 then
        -- 인스턴스 번호가 데이터와 다를 때 (포에버 패치 등): 인스턴스 이름 · 지역 이름으로
        local names = { iname, GetRealZoneText and GetRealZoneText(), GetZoneText and GetZoneText() }
        for _, nm in ipairs(names) do
            if type(nm) == "string" and nm ~= "" and not (issecretvalue and issecretvalue(nm)) then
                for _, d in ipairs(D.dungeons) do if d.ko == nm or d.en == nm then cands[#cands + 1] = d end end
                if #cands == 0 then
                    -- "혈투의 전장" 처럼 날개 이름 앞부분만 같을 때
                    for _, d in ipairs(D.dungeons) do if d.ko:sub(1, #nm) == nm or d.en:sub(1, #nm) == nm then cands[#cands + 1] = d end end
                end
                if #cands > 0 then break end
            end
        end
    end
    if #cands <= 1 then return cands[1] and cands[1].key end
    local pick = DB().wingPick
    if pick and (pick.inst == nil or pick.inst == instID) then
        for _, d in ipairs(cands) do if d.key == pick.key then return d.key end end
    end
    -- 한 인스턴스에 여러 날개 (붉은십자군 수도원 · 혈투의 전장 …): 게임 지도 번호 · 방 이름으로
    local mid = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if mid and not (issecretvalue and issecretvalue(mid)) then
        for _, d in ipairs(cands) do if InList(d.floors, mid) then return d.key end end
    end
    -- 지도 번호가 데이터와 다를 때 (포에버 번호 등): 지금 지도 이름 = 그 날개 층 이름이면
    if mid and not (issecretvalue and issecretvalue(mid)) and C_Map and C_Map.GetMapInfo then
        local okM, mi = pcall(C_Map.GetMapInfo, mid)
        local mname = okM and mi and mi.name
        if type(mname) == "string" and mname ~= "" and not (issecretvalue and issecretvalue(mname)) then
            for _, d in ipairs(cands) do
                for _, fl in ipairs(d.floors or {}) do
                    local okF, fi = pcall(C_Map.GetMapInfo, fl)
                    if okF and fi and fi.name == mname then return d.key end
                end
            end
        end
    end
    for _, d in ipairs(cands) do if RoomHere(d.key) then return d.key end end
    -- 작은 지역 이름에 날개 이름이 들어 있으면 (혈투의 전장: 고르독 = 북쪽 · 굽이나무 = 동쪽 · 왕궁 정원 = 서쪽)
    local WING = {
        diremaul_north = { "고르독", "Gordok" },
        diremaul_east = { "굽이나무", "엘드레타르", "Warpwood", "Eldreth" },
        diremaul_west = { "왕궁", "귀족", "이몰타르", "Capital", "Highborne", "Immol" },
    }
    local subs = { GetSubZoneText and GetSubZoneText(), GetMinimapZoneText and GetMinimapZoneText() }
    if mid and not (issecretvalue and issecretvalue(mid)) and C_Map and C_Map.GetMapInfo then
        local okM, mi = pcall(C_Map.GetMapInfo, mid); if okM and mi then subs[#subs + 1] = mi.name end
    end
    for _, nm in ipairs(subs) do
        if type(nm) == "string" and nm ~= "" and not (issecretvalue and issecretvalue(nm)) then
            for _, d in ipairs(cands) do
                for _, w in ipairs(WING[d.key] or {}) do if nm:find(w, 1, true) then return d.key end end
            end
        end
    end
    return ByEntrance(cands) or cands[1].key
end

----------------------------------------------------------------------
-- 이번 판 기록 (잡은 우두머리)
----------------------------------------------------------------------
local function Run(key)
    local db = DB()
    local r = db.drun
    if not r or r.key ~= key then
        r = { key = key, t = time(), t0 = time(), done = {}, kt = {} }
        db.drun = r
    end
    return r
end
local function StopDone(run, s)
    local enc = s[9]
    if not enc or #enc == 0 then return run.done["s:" .. s[5]] end
    for _, e in ipairs(enc) do if run.done[e] then return true end end
    return false
end
-- 우두머리만 번호 (순서대로) · 다음 차례
local function Bosses(route)
    local list = {}
    for _, s in ipairs(route.stops) do if s[1] == "boss" then list[#list + 1] = s end end
    return list
end
-- 마지막으로 잡은 우두머리 (전투 끝 기록)
local function LastBoss(run, bosses)
    if not run.lastEnc then return end
    for i, bs in ipairs(bosses) do
        if bs[9] then for _, e in ipairs(bs[9]) do if e == run.lastEnc then return bs, i end end end
    end
end
-- 다음 차례: 경로 순서대로가 기본이지만, 순서를 건너뛰어 잡고 있으면 (거꾸로 도는 파티 등)
--   마지막으로 잡은 우두머리에서 가장 가까운 남은 우두머리 (같은 층 먼저)
local function NextBoss(run, bosses)
    local first
    for i, bs in ipairs(bosses) do if not StopDone(run, bs) then first = i; break end end
    if not first then return end
    local lb, li = LastBoss(run, bosses)
    if not lb or li == first - 1 then return first end
    local best, bd
    for i, bs in ipairs(bosses) do
        if not StopDone(run, bs) then
            local d = (bs[3] - lb[3]) ^ 2 + (bs[4] - lb[4]) ^ 2 + ((bs[2] ~= lb[2]) and 4 or 0)
            if not bd or d < bd then best, bd = i, d end
        end
    end
    return best or first
end

-- 지금 여기쯤 (B안): 화면에 뜬 몹 이름표 · 내 대상 · 마우스 · 우두머리 전투로 본 「근처」 멈춤
--   게임이 던전 안 좌표를 안 줘서 (포에버) 경로 자료의 우두머리 · 희귀 · 선택 몹 이름으로 짚어요
local seen = { key = nil, s = nil, t = 0 }
local nameIdx = { key = nil, map = {} }
local function StopByName(key, nm)
    if nameIdx.key ~= key then
        nameIdx.key, nameIdx.map = key, {}
        local route = Data() and D.routes[key]
        if route then
            for _, st in ipairs(route.stops) do
                if st[1] == "boss" or st[1] == "rare" or st[1] == "optional" then
                    for _, n in ipairs({ st[5], st[6] }) do if type(n) == "string" and n ~= "" then nameIdx.map[n] = st end end
                end
            end
        end
    end
    return nameIdx.map[nm]
end
local Paint
local function Saw(st)
    local key = CurrentKey()
    if not (key and st) then return end
    local changed = seen.s ~= st or GetTime() - seen.t > 20
    seen.key, seen.s, seen.t = key, st, GetTime()
    if changed and V and V:IsShown() and Paint then Paint() end
    if changed and ns.DungeonNearToast then pcall(ns.DungeonNearToast, key, st) end
end
local function SawUnit(u)
    if not (IsInInstance and IsInInstance()) then return end
    local ok, nm = pcall(UnitName, u)
    if not ok or type(nm) ~= "string" or (issecretvalue and issecretvalue(nm)) then return end
    local key = CurrentKey()
    if key then Saw(StopByName(key, nm)) end
end
do
    local pe = CreateFrame("Frame")
    for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "ENCOUNTER_START" }) do pcall(pe.RegisterEvent, pe, e) end
    pe:SetScript("OnEvent", function(_, e, a1)
        if e == "NAME_PLATE_UNIT_ADDED" then SawUnit(a1)
        elseif e == "PLAYER_TARGET_CHANGED" then SawUnit("target")
        elseif e == "UPDATE_MOUSEOVER_UNIT" then SawUnit("mouseover")
        elseif e == "ENCOUNTER_START" then
            if not a1 or (issecretvalue and issecretvalue(a1)) then return end
            local key = CurrentKey()
            local route = key and Data() and D.routes[key]
            if not route then return end
            for _, st in ipairs(route.stops) do
                if st[9] then for _, id in ipairs(st[9]) do if id == a1 then Saw(st); return end end end
            end
        end
    end)
end
function ns.DungeonSeen() return seen end

----------------------------------------------------------------------
-- 화면
----------------------------------------------------------------------
local V                 -- 덮개 (지도 칸 전체)
local cv                -- 1002x668 그림판 (크기에 맞게 늘이고 줄여요)
local cur = { key = nil, floor = nil }
local hiddenByUser = false
local openMapID, openT
local previewKey     -- 허브 미리 보기 (던전 밖에서도)
local seenKey        -- 던전 밖: OpenMap 이나 게임 지도가 띄운 던전 지도 (그 던전 경로로 바꿔 보여줘요)

local pools = { tex = {}, arr = {}, line = {}, btn = {} }
local used = { tex = 0, arr = 0, line = 0, btn = 0 }
local function ResetPools()
    for _, k in ipairs({ "tex", "arr", "line", "btn" }) do
        for i = 1, #pools[k] do pools[k][i]:Hide() end
        used[k] = 0
    end
end
local function Tex(layer, sub, arrow)
    local k = arrow and "arr" or "tex"
    used[k] = used[k] + 1
    local t = pools[k][used[k]]
    if not t then t = (arrow and V.arrowLayer or cv):CreateTexture(nil, "BACKGROUND"); pools[k][used[k]] = t end
    t:SetDrawLayer(layer or "BACKGROUND", sub or 0)
    t:SetVertexColor(1, 1, 1, 1); t:SetTexCoord(0, 1, 0, 1); t:SetRotation(0)
    t:ClearAllPoints(); t:Show()
    return t
end
local function Line(x1, y1, x2, y2, w, r, g, b, a, sub, glow)
    used.line = used.line + 1
    local l = pools.line[used.line]
    if not l then l = V.lineLayer:CreateLine(nil, "ARTWORK"); pools.line[used.line] = l end
    l:SetDrawLayer("ARTWORK", sub or 0)
    if glow then
        -- 내비게이션 빛: 가운데가 진하고 가장자리로 흐려지는 그림을 선 굵기 방향으로
        l:SetTexture(MEDIA .. "glowline"); l:SetVertexColor(r, g, b, a or 1); l:SetBlendMode("ADD")
    else
        l:SetBlendMode("BLEND"); l:SetColorTexture(r, g, b, a or 1)
    end
    l:SetThickness(w)
    l:SetStartPoint("TOPLEFT", cv, x1 * MAP_W, -y1 * MAP_H)
    l:SetEndPoint("TOPLEFT", cv, x2 * MAP_W, -y2 * MAP_H)
    l:Show()
    return l
end
local function Pin(size)
    used.btn = used.btn + 1
    local b = pools.btn[used.btn]
    if not b then
        b = CreateFrame("Button", nil, V.pinLayer)
        b.bg = b:CreateTexture(nil, "ARTWORK"); b.bg:SetTexture(MEDIA .. "circle"); b.bg:SetAllPoints()
        b.ring = b:CreateTexture(nil, "BORDER"); b.ring:SetTexture(MEDIA .. "circle")
        b.ring:SetPoint("TOPLEFT", -3, 3); b.ring:SetPoint("BOTTOMRIGHT", 3, -3)
        b.glow = b:CreateTexture(nil, "BACKGROUND"); b.glow:SetTexture(MEDIA .. "circle")
        b.glow:SetPoint("TOPLEFT", -9, 9); b.glow:SetPoint("BOTTOMRIGHT", 9, -9); b.glow:SetBlendMode("ADD")
        b.fs = b:CreateFontString(nil, "OVERLAY"); b.fs:SetFont(NUM, 19, ""); b.fs:SetPoint("CENTER", 0, 0)
        b.icon = b:CreateTexture(nil, "OVERLAY"); b.icon:SetPoint("CENTER"); b.icon:SetSize(14, 14)
        -- 르엘 BiS: 이 우두머리가 주는 "내게 좋은 템" 아이콘 (금빛 테 = BiS · 초록 테 = 업그레이드)
        b.dropEdge = b:CreateTexture(nil, "OVERLAY", nil, 5); b.dropEdge:SetSize(24, 24); b.dropEdge:SetPoint("LEFT", b, "RIGHT", 2, 8)
        b.drop = b:CreateTexture(nil, "OVERLAY", nil, 6); b.drop:SetPoint("TOPLEFT", b.dropEdge, "TOPLEFT", 2, -2); b.drop:SetPoint("BOTTOMRIGHT", b.dropEdge, "BOTTOMRIGHT", -2, 2)
        b.drop:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.dropN = b:CreateFontString(nil, "OVERLAY"); b.dropN:SetFont(NUM, 13, "OUTLINE"); b.dropN:SetPoint("BOTTOMLEFT", b.dropEdge, "BOTTOMRIGHT", 1, -2)
        -- B안 메달: 금테 · 해골 · 번호 리본 · 템 동전
        b.rim = b:CreateTexture(nil, "ARTWORK", nil, 2); b.rim:SetTexture(MEDIA .. "med_rim")
        b.rim:SetPoint("TOPLEFT", -2, 2); b.rim:SetPoint("BOTTOMRIGHT", 2, -2)
        b.skull = b:CreateTexture(nil, "ARTWORK", nil, 3); b.skull:SetTexture(MEDIA .. "med_skull"); b.skull:SetPoint("CENTER", 0, 1)
        b.rib = b:CreateTexture(nil, "OVERLAY", nil, 1); b.rib:SetTexture(MEDIA .. "med_ribbon"); b.rib:SetSize(22, 12)
        b.rib:SetPoint("CENTER", b, "BOTTOM", 0, -2)
        b.ribfs = b:CreateFontString(nil, "OVERLAY", nil, 2); b.ribfs:SetFont(NUM, 11, ""); b.ribfs:SetPoint("CENTER", b.rib, "CENTER", 0, 0)
        b.coin = b:CreateTexture(nil, "OVERLAY", nil, 3); b.coin:SetTexture(MEDIA .. "circle"); b.coin:SetSize(9, 9)
        b.coin:SetPoint("CENTER", b, "TOPRIGHT", -3, -3)
        b.coinRim = b:CreateTexture(nil, "OVERLAY", nil, 2); b.coinRim:SetTexture(MEDIA .. "circle"); b.coinRim:SetSize(12, 12)
        b.coinRim:SetPoint("CENTER", b.coin); b.coinRim:SetVertexColor(0.1, 0.07, 0.04, 1)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pools.btn[used.btn] = b
    end
    b:SetSize(size, size)
    b:SetFrameLevel(V.pinLayer:GetFrameLevel() + 2)
    b.glow:Hide(); b.icon:Hide(); b.icon:SetRotation(0); b.fs:SetText("")
    b.drop:Hide(); b.dropEdge:Hide(); b.dropN:SetText(""); b.drops = nil
    b.rim:Hide(); b.rim:SetDesaturated(false); b.rim:SetVertexColor(1, 1, 1, 1); b.skull:Hide(); b.rib:Hide(); b.rib:SetDesaturated(false); b.ribfs:SetText("")
    b.coin:Hide(); b.coinRim:Hide(); b.ring:Hide(); b.bg:Show(); b:SetAlpha(1)
    b.glow:SetTexture(MEDIA .. "circle"); b.glow:SetBlendMode("ADD")
    b.glow:ClearAllPoints(); b.glow:SetPoint("TOPLEFT", -9, 9); b.glow:SetPoint("BOTTOMRIGHT", 9, -9)
    b:SetScript("OnEnter", nil); b:SetScript("OnClick", nil)
    b:ClearAllPoints(); b:Show()
    return b
end
local function Place(f, x, y) f:SetPoint("CENTER", cv, "TOPLEFT", x * MAP_W, -y * MAP_H) end

-- 지도 그림
local function DrawArt(floor)
    local info = D.floors[floor]
    V.noArt:Hide()
    if info and info.tiles then
        for i = 1, 12 do
            local row, col = math.floor((i - 1) / 4), (i - 1) % 4
            local w = math.min(TILE, MAP_W - col * TILE)
            local h = math.min(TILE, MAP_H - row * TILE)
            local t = Tex("BACKGROUND", 0)
            t:SetTexture(info.tiles[i])
            t:SetSize(w, h)
            t:SetPoint("TOPLEFT", cv, "TOPLEFT", col * TILE, -row * TILE)
            t:SetTexCoord(0, w / TILE, 0, h / TILE)
        end
    elseif info and info.mm then
        for _, p in ipairs(info.mm) do
            local t = Tex("BACKGROUND", math.max(-7, math.min(7, (p[14] or 0) + 1)))
            t:SetTexture(p[1])
            t:SetSize(p[4], p[5])
            t:SetPoint("TOPLEFT", cv, "TOPLEFT", p[2], -p[3])
            t:SetTexCoord(p[6], p[7], p[8], p[9], p[10], p[11], p[12], p[13])
        end
    else
        V.noArt:Show()
    end
end

-- 큰 길을 우두머리(멈춤)마다 구간으로 나눠요: 구간 = 앞 멈춤 → 이 멈춤까지 가는 길
--   멈춤은 길이 그 근처를 처음 제대로 지나가는 곳에서 잘라요 (가장 가까운 거리 + 12픽셀 안에 처음 든 점)
local legCache = {}
local function Legs(key, route)
    if legCache[key] then return legCache[key] end
    local legs = {}
    local si = 1
    local stops = route.stops
    for _, p in ipairs(route.main) do
        local floor, pts = p[1], p[4]
        local n = #pts / 2
        local from = 1
        while stops[si] and stops[si][2] == floor do
            local sx, sy = stops[si][3] * MAP_W, stops[si][4] * MAP_H
            local best = math.huge
            for k = from, n do
                local dx, dy = pts[2 * k - 1] * MAP_W - sx, pts[2 * k] * MAP_H - sy
                local d = math.sqrt(dx * dx + dy * dy)
                if d < best then best = d end
            end
            if best > 60 then
                si = si + 1   -- 큰 길이 그 근처로 안 가요 (곁길 끝 · 희귀): 건너뛰어요
            else
            local cut = n
            for k = from, n do
                local dx, dy = pts[2 * k - 1] * MAP_W - sx, pts[2 * k] * MAP_H - sy
                if math.sqrt(dx * dx + dy * dy) <= best + 12 then cut = k; break end
            end
            local seg = {}
            for k = from, cut do seg[#seg + 1] = pts[2 * k - 1]; seg[#seg + 1] = pts[2 * k] end
            legs[#legs + 1] = { floor = floor, pts = seg, stop = si }
            from = cut
            si = si + 1
            end
        end
        -- 이 층의 남은 길은 다음 멈춤으로 가는 길 (다른 층에 있어요)
        if from < n then
            local seg = {}
            for k = from, n do seg[#seg + 1] = pts[2 * k - 1]; seg[#seg + 1] = pts[2 * k] end
            legs[#legs + 1] = { floor = floor, pts = seg, stop = si }
        end
    end
    legCache[key] = legs
    return legs
end

-- 선 하나: 지금 갈 길 = 진한 분홍 + 테두리 + 화살표 · 앞으로 = 연한 분홍 · 지나온 길 = 흐린 회색 · 곁길 = 흰 점선 느낌
-- 점선 (on 픽셀 그리고 off 픽셀 비우기)
local function Dash(pts, on, off, w, r, g, b, a, sub)
    local n = #pts
    local drawing, carry = true, 0
    for j = 1, n - 3, 2 do
        local x1, y1, x2, y2 = pts[j] * MAP_W, pts[j + 1] * MAP_H, pts[j + 2] * MAP_W, pts[j + 3] * MAP_H
        local dx, dy = x2 - x1, y2 - y1
        local len = math.sqrt(dx * dx + dy * dy)
        local pos = 0
        while len > 0 and pos < len do
            local seg = math.max(0.5, (drawing and on or off) - carry)
            local fits = pos + seg <= len
            local e = fits and (pos + seg) or len
            if drawing then Line((x1 + dx * pos / len) / MAP_W, (y1 + dy * pos / len) / MAP_H, (x1 + dx * e / len) / MAP_W, (y1 + dy * e / len) / MAP_H, w, r, g, b, a, sub) end
            if fits then carry = 0; drawing = not drawing else carry = carry + (len - pos) end
            pos = e
            if not fits then break end
        end
    end
end
-- B안: 지금 갈 길 = 발자국 (번갈아 왼발 · 오른발) · 나머지 = 갈색 점선
local function DrawPath(pts, style)
    local n = #pts
    if n < 4 then return end
    if style == "later" then Dash(pts, 2.2, 5, 2.4, 0.29, 0.2, 0.125, 0.62, 0); return
    elseif style == "walked" then Dash(pts, 2.2, 5, 2.2, 0.29, 0.2, 0.125, 0.32, -1); return
    elseif style ~= "now" then Dash(pts, 2, 6, 1.8, 0.29, 0.2, 0.125, 0.4, -1); return end
    -- 발자국 아래 아주 옅은 분홍 빛 (밝은 지도에서도 길이 보이게)
    for j = 1, n - 3, 2 do Line(pts[j], pts[j + 1], pts[j + 2], pts[j + 3], 14, ACC[1], ACC[2], ACC[3], 0.28, 1, true) end
    local acc, STEP, k = 6, 13, 0
    for j = 1, n - 3, 2 do
        local x1, y1, x2, y2 = pts[j] * MAP_W, pts[j + 1] * MAP_H, pts[j + 2] * MAP_W, pts[j + 3] * MAP_H
        local dx, dy = x2 - x1, y2 - y1
        local len = math.sqrt(dx * dx + dy * dy)
        local pos = 0
        while len > 0 and acc + (len - pos) >= STEP do
            pos = pos + (STEP - acc); acc = 0; k = k + 1
            local f = pos / len
            local side = (k % 2 == 0) and 3.6 or -3.6
            local nx, ny = -dy / len, dx / len
            local t = Tex("OVERLAY", 3, true)
            t:SetTexture(MEDIA .. "med_step"); t:SetSize(7, 14)
            t:SetVertexColor(0.42, 0.16, 0.24, 0.92)
            t:SetPoint("CENTER", cv, "TOPLEFT", x1 + dx * f + nx * side, -(y1 + dy * f + ny * side))
            t:SetRotation(math.atan2(-dy, dx) - math.pi / 2)
        end
        acc = acc + (len - pos)
    end
end

local function TipStop(self)
    local s = self.stop
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText((self.num and (self.num .. " · ") or "") .. Pick(s[5], s[6]), ACC[1], ACC[2], ACC[3])
    local note = Pick(s[7], s[8])
    if note and note ~= "" then GameTooltip:AddLine(note, 1, 1, 1, true) end
    if s[1] == "optional" then GameTooltip:AddLine(T("선택 · 안 잡아도 돼요"), 0.7, 0.7, 0.7)
    elseif s[1] == "rare" then GameTooltip:AddLine(T("희귀 · 있을 때만"), 0.7, 0.7, 0.7) end
    -- 르엘 BiS: 내게 좋은 드랍
    if self.drops and #self.drops > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine((T("내게 좋은 드랍 %d개")):format(#self.drops), 0.96, 0.78, 0.42)
        for _, it in ipairs(self.drops) do
            local right = it.bis and "BiS" or it.gainText or (it.gain and ("+%.0f%%"):format(it.gain)) or T("빈 칸")
            local r, g, bb = 0.5, 0.86, 0.6
            if it.bis then r, g, bb = 0.96, 0.78, 0.42 end
            GameTooltip:AddDoubleLine("|T" .. (it.icon or 134400) .. ":16:16:0:0|t " .. (it.name or "?") .. "  |cffa8928f" .. (it.slot or "") .. "|r", right, 1, 1, 1, r, g, bb)
        end
    end
    GameTooltip:AddLine(self.done and T("잡았어요 · 오른쪽 클릭 = 되돌리기") or T("오른쪽 클릭 = 잡았어요로 표시"), 0.55, 0.55, 0.55)
    GameTooltip:Show()
end

local function ToggleDone(s)
    local run = Run(cur.key)
    local enc = s[9]
    local k = (enc and enc[1]) or ("s:" .. s[5])
    if StopDone(run, s) then
        if enc then for _, e in ipairs(enc) do run.done[e] = nil end end
        run.done["s:" .. s[5]] = nil
    else run.done[k] = true end
    Paint()
end

function Paint()
    if not V or not V:IsShown() or not cur.key then return end
    local route = D.routes[cur.key]
    local dg = Dungeon(cur.key)
    ResetPools()
    DrawArt(cur.floor)
    if route then
        for _, p in ipairs(route.side) do if p[1] == cur.floor then DrawPath(p[3], "side") end end
    end
    local run = Run(cur.key)
    if route then
        -- 구간마다: 그 멈춤을 잡았으면 지나온 길 · 아직이고 그 앞 우두머리를 다 잡았으면 지금 갈 길 · 나머지는 앞으로
        local legs = Legs(cur.key, route)
        local firstOpenBoss
        for i, s in ipairs(route.stops) do if s[1] == "boss" and not StopDone(run, s) then firstOpenBoss = i; break end end
        -- 거꾸로 · 건너뛰며 도는 중이면: 마지막으로 잡은 우두머리 ↔ 다음 우두머리 사이만 「지금 갈 길」
        local nowLo, nowHi
        do
            local bl = Bosses(route)
            local ni = NextBoss(run, bl)
            local lb = LastBoss(run, bl)
            local nb = ni and bl[ni]
            local nIdx, lIdx
            for i, st in ipairs(route.stops) do if st == nb then nIdx = i end; if st == lb then lIdx = i end end
            if nIdx and lIdx and nIdx ~= firstOpenBoss then nowLo, nowHi = math.min(nIdx, lIdx), math.max(nIdx, lIdx) end
        end
        -- 그 우두머리로 가는 구간이 따로 없으면 (다른 멈춤 구간에 묻혔으면) 그다음 구간까지가 지금 갈 길
        if firstOpenBoss then
            local tgt
            for _, lg in ipairs(legs) do if lg.stop >= firstOpenBoss and (not tgt or lg.stop < tgt) then tgt = lg.stop end end
            firstOpenBoss = tgt or firstOpenBoss
        end
        local order = { walked = 1, later = 2, now = 3 }
        local todo = {}
        for _, lg in ipairs(legs) do
            if lg.floor == cur.floor then
                local s = route.stops[lg.stop]
                local st
                if nowLo and lg.stop > nowLo and lg.stop <= nowHi then st = "now"
                elseif s and StopDone(run, s) then st = "walked"
                elseif not s then st = firstOpenBoss and "later" or "walked"
                elseif not nowLo and firstOpenBoss and lg.stop <= firstOpenBoss then st = "now"
                else st = "later" end
                todo[#todo + 1] = { lg, st }
            end
        end
        table.sort(todo, function(a, b) return order[a[2]] < order[b[2]] end)   -- 지금 갈 길이 맨 위에
        for _, t in ipairs(todo) do DrawPath(t[1].pts, t[2]) end
    end
    local bosses = route and Bosses(route) or {}
    local nextIdx = NextBoss(run, bosses)
    if route then
        -- 우두머리 번호 · 선택/희귀 점
        local bi = 0
        local drops
        if _G.LeelUI_BiSDungeonDrops then
            local okD, dd = pcall(_G.LeelUI_BiSDungeonDrops, cur.key)
            if okD then drops = dd end
        end
        for si, s in ipairs(route.stops) do
            local isBoss = s[1] == "boss"
            if isBoss then bi = bi + 1 end
            if s[2] == cur.floor then
                local done = StopDone(run, s)
                local nxt = isBoss and bi == nextIdx
                local b = Pin(isBoss and (done and 26 or (nxt and 36 or 30)) or 16)
                b.stop, b.num, b.done = s, isBoss and bi or nil, done
                Place(b, s[3], s[4])
                b.rim:Show()
                if isBoss then
                    local sz = b:GetWidth()
                    b.skull:SetSize(sz * 0.62, sz * 0.62); b.skull:Show()
                    b.rib:Show(); b.ribfs:SetText(tostring(bi))
                    if done then
                        b.bg:SetVertexColor(0.24, 0.22, 0.21, 1)
                        b.rim:SetDesaturated(true); b.rim:SetVertexColor(0.72, 0.7, 0.66, 1)
                        b.skull:SetVertexColor(0.56, 0.53, 0.49, 1)
                        b.rib:SetDesaturated(true); b.ribfs:SetTextColor(0.62, 0.6, 0.56)
                    elseif nxt then
                        b.bg:SetVertexColor(0.23, 0.12, 0.15, 1)
                        b.skull:SetVertexColor(1, 0.84, 0.88, 1); b.ribfs:SetTextColor(1, 0.84, 0.88)
                        b.glow:SetTexture(MEDIA .. "glow_soft"); b.glow:ClearAllPoints(); b.glow:SetPoint("CENTER"); b.glow:SetSize(sz * 2.4, sz * 2.4)
                        b.glow:SetVertexColor(1, 0.75, 0.82, 0.7); b.glow:Show()
                        b:SetFrameLevel(V.pinLayer:GetFrameLevel() + 4)
                    else
                        b.bg:SetVertexColor(0.165, 0.11, 0.07, 1)
                        b.skull:SetVertexColor(0.96, 0.906, 0.776, 1); b.ribfs:SetTextColor(0.96, 0.906, 0.776)
                    end
                else
                    -- 선택 · 희귀: 은빛 테 + 별
                    b.bg:SetVertexColor(0.165, 0.11, 0.07, 1)
                    b.rim:SetDesaturated(true); b.rim:SetVertexColor(1, 1, 1, 1)
                    b.icon:SetTexture(MEDIA .. "med_star"); b.icon:SetSize(11, 11); b.icon:SetVertexColor(0.93, 0.91, 0.87, 1); b.icon:Show()
                    if done then b:SetAlpha(0.5) end
                end
                -- 르엘 BiS: 이 멈춤에서 나오는 내게 좋은 템
                local dl = drops and drops[si]
                if dl and #dl > 0 then
                    -- 템 아이콘 대신 작은 동전 (금 = BiS · 초록 = 업그레이드) · 목록은 마우스를 올리면
                    b.drops = dl
                    local bis = false
                    for _, it in ipairs(dl) do if it.bis then bis = true end end
                    if bis then b.coin:SetVertexColor(1, 0.82, 0.35, 1) else b.coin:SetVertexColor(0.5, 0.86, 0.6, 1) end
                    b.coin:Show(); b.coinRim:Show()
                end
                -- 르엘 BiS 에서 "던전 경로 보기": 그 템이 나오는 멈춤을 금빛으로
                if cur.star == si and cur.starKey == cur.key then
                    local sz = b:GetWidth()
                    b.glow:SetTexture(MEDIA .. "glow_soft"); b.glow:ClearAllPoints(); b.glow:SetPoint("CENTER"); b.glow:SetSize(sz * 2.6, sz * 2.6)
                    b.glow:SetVertexColor(1, 0.82, 0.35, 0.9); b.glow:Show(); b:SetAlpha(1)
                    b.rim:SetDesaturated(false); b.rim:SetVertexColor(1, 1, 1, 1)
                end
                b:RegisterForClicks("RightButtonUp")
                b:SetScript("OnEnter", TipStop)
                b:SetScript("OnClick", function(self) ToggleDone(self.stop) end)
            end
        end
        -- 메모 (노란 !)
        for _, n in ipairs(route.notes) do
            if n[1] == cur.floor then
                local b = Pin(20)
                Place(b, n[2], n[3])
                b.bg:Hide()
                b.icon:SetTexture(MEDIA .. "med_note"); b.icon:SetSize(20, 20); b.icon:SetVertexColor(1, 1, 1, 1); b.icon:Show()
                b.text = Pick(n[4], n[5])
                b:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(T("메모"), 1, 0.82, 0.35)
                    GameTooltip:AddLine(self.text, 1, 1, 1, true); GameTooltip:Show()
                end)
            end
        end
        -- 계단 · 층 잇기 (누르면 그 층으로)
        for _, l in ipairs(route.links) do
            if l[1] == cur.floor then
                local b = Pin(22)
                Place(b, l[2], l[3])
                b.bg:SetVertexColor(0.165, 0.11, 0.07, 1); b.rim:Show()
                local up = l[5] == "^"
                b.icon:SetTexture(MEDIA .. "exit_glyph"); b.icon:SetSize(14, 14); b.icon:SetVertexColor(0.62, 0.89, 0.75, 1)
                b.icon:SetRotation(up and (math.pi / 2) or (-math.pi / 2)); b.icon:Show()
                b.to = l[4]
                b:RegisterForClicks("LeftButtonUp")
                b:SetScript("OnEnter", function(self)
                    local fi = D.floors[self.to]
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetText(T(up and "위층으로" or "아래층으로"), 0.62, 0.89, 0.75)
                    if fi then GameTooltip:AddLine(Pick(fi.ko, fi.en), 1, 1, 1) end
                    GameTooltip:AddLine(T("누르면 그 층 지도"), 0.55, 0.55, 0.55); GameTooltip:Show()
                end)
                b:SetScript("OnClick", function(self) cur.floor = self.to; Paint() end)
            end
        end
    end
    -- 지금 여기쯤: ① 몹 이름표 · 우두머리 전투로 본 멈춤 (30초) ② 게임이 알려주는 방 ③ 보스 진행 (잡은 곳 → 다음 우두머리 사이)
    local here = RoomHere(cur.key)
    local near = (seen.key == cur.key and seen.s and GetTime() - seen.t < 30) and seen.s or nil
    if near then here = { floor = near[2], u = near[3], v = near[4], name = Pick(near[5], near[6]), near = true } end
    V.here:Hide(); V.guess:Hide()
    V.here.t0 = here and here.near and seen.t or nil
    if not here and route then
        local nx = nextIdx and bosses[nextIdx]
        local pv = LastBoss(run, bosses) or (nextIdx and nextIdx > 1 and bosses[nextIdx - 1]) or nil
        local pf, px, py
        if pv then pf, px, py = pv[2], pv[3], pv[4]
        else local m1 = route.main[1]; if m1 and #m1[4] >= 2 then pf, px, py = m1[1], m1[4][1], m1[4][2] end end
        if nx and pf == nx[2] and pf == cur.floor then
            local g = V.guess
            g:ClearAllPoints(); Place(g, px + (nx[3] - px) * 0.45, py + (nx[4] - py) * 0.45)
            g.tag.fs:SetText(T("지금 여기쯤"))
            g.tag:SetWidth(g.tag.fs:GetStringWidth() + 22)
            g:Show()
        end
    end
    if here and here.floor == cur.floor then
        local hr = V.here
        hr:ClearAllPoints(); Place(hr, here.u, here.v)
        hr.name = here.name
        hr.near = here.near
        hr.tag.fs:SetText((here.near and T("근처") or T("여기쯤")) .. " · " .. tostring(here.name))
        hr.tag:SetWidth(hr.tag.fs:GetStringWidth() + 20)
        hr.tag:ClearAllPoints()
        if here.u > 0.72 then hr.tag:SetPoint("RIGHT", hr, "LEFT", -6, 0) else hr.tag:SetPoint("LEFT", hr, "RIGHT", 6, 0) end
        hr:Show()
    end
    -- C안: 다음 우두머리 옆에 분홍 꼬리표 · 입구에 "출발" · 왼쪽 위 작은 진행 칩
    V.tag:Hide(); V.start:Hide()
    local s = nextIdx and bosses[nextIdx]
    if s and s[2] == cur.floor then
        V.tag.fs:SetText(Pick(s[5], s[6]))
        V.tag:SetWidth(math.max(V.tag.fs:GetStringWidth(), V.tag.k:GetStringWidth()) + 22)
        V.tag:ClearAllPoints()
        if s[3] > 0.72 then V.tag:SetPoint("RIGHT", cv, "TOPLEFT", s[3] * MAP_W - 40, -s[4] * MAP_H)
        else V.tag:SetPoint("LEFT", cv, "TOPLEFT", s[3] * MAP_W + 26, -s[4] * MAP_H) end
        V.tag.stop, V.tag.num = s, nextIdx
        V.tag:Show()
    end
    local m1 = route and route.main[1]
    if m1 and m1[1] == cur.floor and #m1[4] >= 2 then
        V.start:ClearAllPoints(); V.start:SetPoint("CENTER", cv, "TOPLEFT", m1[4][1] * MAP_W, -m1[4][2] * MAP_H)
        V.start:Show()
    end
    local chip = V.pill
    local doneN = 0
    for _, bs in ipairs(bosses) do if StopDone(run, bs) then doneN = doneN + 1 end end
    if s and s[2] ~= cur.floor then
        local fl = D.floors[s[2]]
        chip.fs:SetText(doneN .. "/" .. #bosses .. "   |cffa99692" .. T("다음") .. "|r " .. Pick(s[5], s[6])
            .. (fl and ("  |cff9fe3c0(" .. Pick(fl.ko, fl.en) .. ")|r") or ""))
    elseif s then chip.fs:SetText(doneN .. "/" .. #bosses .. (near and ("   |cffffd36b" .. T("근처") .. " " .. Pick(near[5], near[6]) .. "|r") or ""))
    elseif #bosses > 0 then chip.fs:SetText("|cff9fe3c0" .. #bosses .. "/" .. #bosses .. "  " .. T("다 잡았어요") .. "|r")
    else chip.fs:SetText(Pick(dg.ko, dg.en)) end
    chip.stop, chip.num = s, nextIdx
    chip:SetWidth(chip.fs:GetStringWidth() + 46)
    -- 날개 단추: 같은 인스턴스에 날개가 여럿이면 (혈투의 전장 동 · 서 · 북) · 게임이 못 알려 줄 때 직접 고르기
    V.wingBtns = V.wingBtns or {}
    for _, b in ipairs(V.wingBtns) do b:Hide() end
    local wings = {}
    if dg and dg.inst then for _, d in ipairs(D.dungeons) do if d.inst == dg.inst then wings[#wings + 1] = d end end end
    local nFloors = (dg and #dg.floors > 1) and #dg.floors or 0
    if #wings > 1 then
        for i, d in ipairs(wings) do
            local b = V.wingBtns[i]
            if not b then
                b = CreateFrame("Button", nil, V)
                b:SetSize(56, 22)
                b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetTexture(MEDIA .. "pill22")
                b.fs = MakeFS(b, 12); b.fs:SetPoint("CENTER")
                b:SetScript("OnLeave", function() GameTooltip:Hide() end)
                V.wingBtns[i] = b
            end
            b:SetFrameLevel(V:GetFrameLevel() + 20)
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", V, "TOPLEFT", 12, -48 - (nFloors + (nFloors > 0 and 0.4 or 0)) * 26 - (i - 1) * 26)
            local nm = Pick(d.ko, d.en) or d.key
            b.fs:SetText((nm:match("%((.-)%)") or nm:match(":%s*(.+)$") or nm))
            local on = d.key == cur.key
            if on then b.bg:SetVertexColor(0.62, 0.89, 0.75, 1); b.fs:SetTextColor(0.1, 0.2, 0.15)
            else b.bg:SetVertexColor(0.2, 0.15, 0.14, 0.95); b.fs:SetTextColor(0.85, 0.78, 0.76) end
            b.key = d.key
            b:SetScript("OnClick", function(self)
                local inInst = IsInInstance()
                if inInst then
                    local _, _, _, _, _, _, _, iid = GetInstanceInfo()
                    if issecretvalue and issecretvalue(iid) then iid = nil end
                    DB().wingPick = { key = self.key, inst = iid }
                    -- 들어오기 직전 바깥 자리 = 이 날개 입구로 배워 둬요
                    local lo = DB().lastOut
                    if lo and (time() - (lo.t or 0)) < 1800 then
                        DB().wingSeen = DB().wingSeen or {}
                        local l = DB().wingSeen[self.key] or {}
                        DB().wingSeen[self.key] = l
                        if #l < 6 then l[#l + 1] = { lo.x, lo.y } end
                    end
                else
                    previewKey = self.key
                end
                ckT = 0; cur.floor = nil
                if ns.DungeonUpdate then ns.DungeonUpdate(true) end
            end)
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(Pick(d.ko, d.en) or "")
                GameTooltip:AddLine(T("다른 날개면 눌러서 바꿔요"), 0.8, 0.75, 0.73, true); GameTooltip:Show()
            end)
            b:Show()
        end
    end
    -- 층 단추
    for i, b in ipairs(V.floorBtns) do b:Hide() end
    if dg and #dg.floors > 1 then
        for i, f in ipairs(dg.floors) do
            local b = V.floorBtns[i]
            if not b then
                b = CreateFrame("Button", nil, V)
                b:SetSize(56, 22)
                b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetTexture(MEDIA .. "pill22")
                b.fs = MakeFS(b, 12); b.fs:SetPoint("CENTER")
                b:SetScript("OnLeave", function() GameTooltip:Hide() end)
                V.floorBtns[i] = b
            end
            b:SetFrameLevel(V:GetFrameLevel() + 20)
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", V, "TOPLEFT", 12, -48 - (i - 1) * 26)
            b.fs:SetText(i .. T("층"))
            local on = f == cur.floor
            if on then b.bg:SetVertexColor(ACC[1], ACC[2], ACC[3], 1); b.fs:SetTextColor(0.23, 0.11, 0.14)
            else b.bg:SetVertexColor(0.2, 0.15, 0.14, 0.95); b.fs:SetTextColor(0.85, 0.78, 0.76) end
            b.floor = f
            b:SetScript("OnClick", function(self) cur.floor = self.floor; cur.manualT = GetTime(); Paint() end)
            b:SetScript("OnEnter", function(self)
                local fi = D.floors[self.floor]
                if fi then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(Pick(fi.ko, fi.en)); GameTooltip:Show() end
            end)
            b:Show()
        end
    end
end

-- 크기 맞추기 (지도 칸에 꽉 · 비율 그대로)
local function Fit()
    if not V then return end
    local w, h = V:GetWidth(), V:GetHeight()
    if not w or w < 10 or not h or h < 10 then return end
    local s = math.min(w / MAP_W, h / MAP_H)
    cv:SetScale(s)
    cv:ClearAllPoints(); cv:SetPoint("CENTER", V, "CENTER", 0, 0)
end

local function Build()
    local wm = WorldMapFrame
    local sc = wm.ScrollContainer
    V = CreateFrame("Frame", "LeelMap_DungeonView", wm)
    V:SetAllPoints(sc)
    V:SetFrameLevel(sc:GetFrameLevel() + 40)
    V:EnableMouse(true)
    V.bg = V:CreateTexture(nil, "BACKGROUND", nil, -8); V.bg:SetAllPoints(); V.bg:SetColorTexture(0.06, 0.045, 0.04, 1)
    cv = CreateFrame("Frame", nil, V); cv:SetSize(MAP_W, MAP_H)
    V.lineLayer = CreateFrame("Frame", nil, cv); V.lineLayer:SetAllPoints(cv); V.lineLayer:SetFrameLevel(cv:GetFrameLevel() + 2)
    V.arrowLayer = CreateFrame("Frame", nil, cv); V.arrowLayer:SetAllPoints(cv); V.arrowLayer:SetFrameLevel(cv:GetFrameLevel() + 4)
    V.pinLayer = CreateFrame("Frame", nil, cv); V.pinLayer:SetAllPoints(cv); V.pinLayer:SetFrameLevel(cv:GetFrameLevel() + 6)
    V.noArt = MakeFS(cv, 16, { 0.6, 0.55, 0.53 }); V.noArt:SetPoint("CENTER")
    V.noArt:SetText(T("이 층은 게임에 지도 그림이 없어요 · 경로만 보여줘요"))
    -- 왼쪽 위: 작은 진행 칩 (몇 마리 잡았나 · 다음이 다른 층이면 그 이름) + 끄기
    local pill = CreateFrame("Button", nil, V)
    pill:SetHeight(26); pill:SetPoint("TOPLEFT", V, "TOPLEFT", 12, -10); pill:SetFrameLevel(V:GetFrameLevel() + 20)
    pill.bg = pill:CreateTexture(nil, "BACKGROUND"); pill.bg:SetAllPoints(); pill.bg:SetTexture(MEDIA .. "pill22")
    pill.bg:SetVertexColor(0.1, 0.075, 0.07, 0.92)
    pill.ic = pill:CreateTexture(nil, "ARTWORK"); pill.ic:SetTexture(MEDIA .. "icon"); pill.ic:SetSize(18, 18); pill.ic:SetPoint("LEFT", 6, 0)
    pill.fs = MakeFS(pill, 13, ACC); pill.fs:SetPoint("LEFT", pill.ic, "RIGHT", 6, 0)
    pill:SetScript("OnEnter", function(self)
        local dg = Dungeon(cur.key)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetText(dg and Pick(dg.ko, dg.en) or "", ACC[1], ACC[2], ACC[3])
        local s = self.stop
        if s then
            GameTooltip:AddLine(T("다음") .. " · " .. self.num .. " " .. Pick(s[5], s[6]), 1, 1, 1)
            local note = Pick(s[7], s[8]); if note and note ~= "" then GameTooltip:AddLine(note, 0.85, 0.85, 0.85, true) end
            if s[2] ~= cur.floor then GameTooltip:AddLine(T("누르면 그 층 지도"), 0.55, 0.55, 0.55) end
        end
        GameTooltip:AddLine(T("오른쪽 클릭 = 새 판 (잡은 표시 지우기)"), 0.95, 0.70, 0.76)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(T("경로 데이터: Forever Dungeon Routes (Checkov23, MIT)"), 0.45, 0.45, 0.45)
        GameTooltip:Show()
    end)
    pill:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pill:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pill:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" then
            DB().drun = nil
            print("|cfff2b3c2[르엘 지도]|r " .. T("새 판으로 시작해요 · 잡은 표시를 지웠어요"))
            Paint(); return
        end
        if self.stop then cur.floor = self.stop[2]; Paint() end
    end)
    V.pill = pill
    local off = CreateFrame("Button", nil, V)
    off:SetSize(26, 26); off:SetPoint("LEFT", pill, "RIGHT", 6, 0); off:SetFrameLevel(V:GetFrameLevel() + 20)
    off.bg = off:CreateTexture(nil, "BACKGROUND"); off.bg:SetAllPoints(); off.bg:SetTexture(MEDIA .. "circle")
    off.bg:SetVertexColor(0.1, 0.075, 0.07, 0.92)
    off.ic = off:CreateTexture(nil, "ARTWORK"); off.ic:SetTexture(MEDIA .. "ic_x"); off.ic:SetSize(14, 14); off.ic:SetPoint("CENTER")
    off.ic:SetVertexColor(0.85, 0.78, 0.76)
    off:SetScript("OnClick", function() hiddenByUser = true; V:Hide() end)
    off:SetScript("OnEnter", function(self)
        self.ic:SetVertexColor(ACC[1], ACC[2], ACC[3])
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT"); GameTooltip:SetText(T("경로 지도 끄기"))
        GameTooltip:AddLine(T("지도를 다시 열면 또 떠요 · 아예 끄기는 허브 > 지도"), 0.7, 0.7, 0.7, true); GameTooltip:Show()
    end)
    off:SetScript("OnLeave", function(self) self.ic:SetVertexColor(0.85, 0.78, 0.76); GameTooltip:Hide() end)
    -- 다음 우두머리 옆 분홍 꼬리표 (지도 위 · 지도와 같이 커지고 작아져요)
    local tag = CreateFrame("Button", nil, V.pinLayer)
    -- B안 깃발: 어두운 몸통 + 금 선 + 오른쪽 홈
    tag:SetHeight(34); tag:SetFrameLevel(V.pinLayer:GetFrameLevel() + 8)
    tag.bg = tag:CreateTexture(nil, "BACKGROUND"); tag.bg:SetAllPoints(); tag.bg:SetColorTexture(0.165, 0.11, 0.07, 0.94)
    local GOLD = { 0.79, 0.59, 0.24 }
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" } }) do
        local t = tag:CreateTexture(nil, "BORDER"); t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1); t:SetHeight(1.5)
        t:SetPoint(e[1]); t:SetPoint(e[2])
    end
    local le = tag:CreateTexture(nil, "BORDER"); le:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1); le:SetWidth(1.5)
    le:SetPoint("TOPLEFT"); le:SetPoint("BOTTOMLEFT")
    tag.tip = tag:CreateTexture(nil, "BACKGROUND"); tag.tip:SetTexture(MEDIA .. "med_flag")
    tag.tip:SetPoint("TOPLEFT", tag, "TOPRIGHT", 0, 2.4); tag.tip:SetPoint("BOTTOMLEFT", tag, "BOTTOMRIGHT", 0, -2.4); tag.tip:SetWidth(18)
    tag.k = tag:CreateFontString(nil, "OVERLAY"); tag.k:SetFont(FontOf(), 10, ""); tag.k:SetPoint("TOPLEFT", 10, -4)
    tag.k:SetTextColor(GOLD[1] + 0.1, GOLD[2] + 0.1, GOLD[3]); tag.k:SetText(T("다음"))
    tag.fs = tag:CreateFontString(nil, "OVERLAY"); tag.fs:SetFont(FontOf(), 14, ""); tag.fs:SetPoint("BOTTOMLEFT", 10, 4)
    tag.fs:SetTextColor(1, 0.84, 0.88)
    tag:SetScript("OnEnter", function(self) TipStop(self) end)
    tag:RegisterForClicks("RightButtonUp")
    tag:SetScript("OnClick", function(self) if self.stop then ToggleDone(self.stop) end end)
    tag:SetScript("OnLeave", function() GameTooltip:Hide() end)
    V.tag = tag
    -- 입구 "출발"
    local start = CreateFrame("Frame", nil, V.pinLayer)
    start:SetSize(22, 22); start:SetFrameLevel(V.pinLayer:GetFrameLevel() + 7)
    start.bg = start:CreateTexture(nil, "BACKGROUND"); start.bg:SetAllPoints(); start.bg:SetTexture(MEDIA .. "circle")
    start.bg:SetVertexColor(0.165, 0.11, 0.07, 1)
    start.rim = start:CreateTexture(nil, "ARTWORK"); start.rim:SetTexture(MEDIA .. "med_rim"); start.rim:SetPoint("TOPLEFT", -2, 2); start.rim:SetPoint("BOTTOMRIGHT", 2, -2)
    start.ic = start:CreateTexture(nil, "OVERLAY"); start.ic:SetTexture(MEDIA .. "med_door"); start.ic:SetSize(13, 13); start.ic:SetPoint("CENTER", 0, -1)
    start.ic:SetVertexColor(1, 0.906, 0.64)
    start:EnableMouse(true)
    start:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(T("입구")); GameTooltip:Show() end)
    start:SetScript("OnLeave", function() GameTooltip:Hide() end)
    V.start = start
    -- 여기쯤: 게임이 던전 안 좌표를 안 줘서 방 이름으로 짚어요 · 퍼지는 고리 + 꼬리표
    local hr = CreateFrame("Frame", nil, V.pinLayer)
    hr:SetSize(22, 22); hr:SetFrameLevel(V.pinLayer:GetFrameLevel() + 30)
    hr.wave = hr:CreateTexture(nil, "BACKGROUND"); hr.wave:SetTexture(MEDIA .. "circle"); hr.wave:SetPoint("CENTER")
    hr.wave:SetVertexColor(1, 0.75, 0.82, 0.6)
    hr.wave2 = hr:CreateTexture(nil, "BACKGROUND"); hr.wave2:SetTexture(MEDIA .. "circle"); hr.wave2:SetPoint("CENTER")
    hr.wave2:SetVertexColor(1, 0.75, 0.82, 0.6)
    hr.ring = hr:CreateTexture(nil, "OVERLAY", nil, 2); hr.ring:SetTexture(MEDIA .. "med_rim"); hr.ring:SetSize(22, 22); hr.ring:SetPoint("CENTER")
    hr.dot = hr:CreateTexture(nil, "OVERLAY"); hr.dot:SetTexture(MEDIA .. "circle"); hr.dot:SetSize(17, 17); hr.dot:SetPoint("CENTER")
    hr.dot:SetVertexColor(ACC[1], ACC[2], ACC[3], 1)
    hr.tag = CreateFrame("Frame", nil, hr); hr.tag:SetHeight(22)
    hr.tag.bg = hr.tag:CreateTexture(nil, "BACKGROUND"); hr.tag.bg:SetAllPoints(); hr.tag.bg:SetTexture(MEDIA .. "pill22")
    hr.tag.bg:SetVertexColor(0.165, 0.11, 0.07, 0.92)
    hr.tag.rim = hr.tag:CreateTexture(nil, "BORDER"); hr.tag.rim:SetAllPoints(); hr.tag.rim:SetTexture(MEDIA .. "pill22rim")
    hr.tag.rim:SetVertexColor(0.79, 0.59, 0.24, 1)
    hr.tag.fs = hr.tag:CreateFontString(nil, "OVERLAY"); hr.tag.fs:SetFont(FontOf(), 13, ""); hr.tag.fs:SetPoint("CENTER")
    hr.tag.fs:SetTextColor(1, 0.84, 0.88)
    hr:EnableMouse(true)
    hr:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(T("여기 (대략)"), 1, 0.84, 0.36)
        GameTooltip:AddLine(self.name or "", 1, 1, 1)
        GameTooltip:AddLine(self.near and T("화면에 이 몹이 보였어요 (이름표 · 대상 · 전투) · 30초 동안 서서히 흐려져요")
            or T("게임이 던전 안 내 자리를 안 알려줘서 지금 있는 구역으로 짚어요"), 0.55, 0.55, 0.55, true); GameTooltip:Show()
    end)
    hr:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hr:SetScript("OnUpdate", function(self)
        local t = GetTime()
        for k, w in ipairs({ self.wave, self.wave2 }) do
            local p = ((t + (k - 1) * 0.8) % 1.6) / 1.6
            w:SetSize(22 + 40 * p, 22 + 40 * p); w:SetAlpha((1 - p) * 0.7)
        end
        -- 이름표로 본 「근처」는 30초 동안 서서히 흐려져요
        if self.t0 then
            local age = t - self.t0
            if age > 30 then self.t0 = nil; self:Hide(); if Paint then Paint() end return end
            self:SetAlpha(1 - math.max(0, age - 10) / 25)
        else self:SetAlpha(1) end
    end)
    hr:Hide()
    V.here = hr
    -- 지금 여기쯤 (보스 진행): 잡은 곳 → 다음 우두머리 사이에 분홍 번짐 + 꼬리표
    local gs = CreateFrame("Frame", nil, V.pinLayer)
    gs:SetSize(24, 24); gs:SetFrameLevel(V.pinLayer:GetFrameLevel() + 6)
    gs.glow = gs:CreateTexture(nil, "BACKGROUND"); gs.glow:SetTexture(MEDIA .. "glow_soft"); gs.glow:SetBlendMode("ADD")
    gs.glow:SetPoint("CENTER"); gs.glow:SetSize(56, 56); gs.glow:SetVertexColor(ACC[1], ACC[2], ACC[3], 0.6)
    gs.dot = gs:CreateTexture(nil, "ARTWORK"); gs.dot:SetTexture(MEDIA .. "circle"); gs.dot:SetSize(9, 9); gs.dot:SetPoint("CENTER")
    gs.dot:SetVertexColor(0.42, 0.16, 0.24, 1)
    gs.tag = CreateFrame("Frame", nil, gs); gs.tag:SetHeight(22); gs.tag:SetPoint("BOTTOM", gs, "TOP", 0, 4)
    gs.tag.bg = gs.tag:CreateTexture(nil, "BACKGROUND"); gs.tag.bg:SetAllPoints(); gs.tag.bg:SetTexture(MEDIA .. "pill22")
    gs.tag.bg:SetVertexColor(0.165, 0.11, 0.07, 0.92)
    gs.tag.rim = gs.tag:CreateTexture(nil, "BORDER"); gs.tag.rim:SetAllPoints(); gs.tag.rim:SetTexture(MEDIA .. "pill22rim")
    gs.tag.rim:SetVertexColor(0.79, 0.59, 0.24, 1)
    gs.tag.fs = gs.tag:CreateFontString(nil, "OVERLAY"); gs.tag.fs:SetFont(FontOf(), 13, ""); gs.tag.fs:SetPoint("CENTER")
    gs.tag.fs:SetTextColor(1, 0.89, 0.92)
    gs:EnableMouse(true)
    gs:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(T("지금 여기쯤"))
        GameTooltip:AddLine(T("게임이 던전 안 내 자리를 안 알려줘서, 잡은 우두머리와 다음 우두머리 사이로 짚었어요. 몹을 보면 그 자리로 옮겨가요."), 0.8, 0.75, 0.73, true)
        GameTooltip:Show()
    end)
    gs:SetScript("OnLeave", function() GameTooltip:Hide() end)
    gs:SetScript("OnUpdate", function(self)
        local p = (math.sin(GetTime() * 2.2) + 1) / 2
        self.glow:SetAlpha(0.35 + 0.3 * p)
    end)
    gs:Hide()
    V.guess = gs
    -- 아래 가운데 범례 한 줄
    local lg = CreateFrame("Frame", nil, V)
    lg:SetHeight(24); lg:SetPoint("BOTTOM", V, "BOTTOM", 0, 10); lg:SetFrameLevel(V:GetFrameLevel() + 20)
    lg.bg = lg:CreateTexture(nil, "BACKGROUND"); lg.bg:SetAllPoints(); lg.bg:SetTexture(MEDIA .. "pill22")
    lg.bg:SetVertexColor(0.1, 0.075, 0.07, 0.85)
    lg.rim = lg:CreateTexture(nil, "BORDER"); lg.rim:SetAllPoints(); lg.rim:SetTexture(MEDIA .. "pill22rim"); lg.rim:SetVertexColor(0.79, 0.59, 0.24, 0.8)
    local x = 12
    local function Item(build, label)
        local f = CreateFrame("Frame", nil, lg); f:SetSize(16, 16); f:SetPoint("LEFT", lg, "LEFT", x, 0)
        build(f)
        local fs = MakeFS(lg, 11.5, { 0.93, 0.88, 0.8 }); fs:SetPoint("LEFT", f, "RIGHT", 4, 0); fs:SetText(T(label))
        x = x + 20 + fs:GetStringWidth() + 12
    end
    local function Medal(f, icon, col, desat)
        local bg = f:CreateTexture(nil, "ARTWORK"); bg:SetTexture(MEDIA .. "circle"); bg:SetAllPoints(); bg:SetVertexColor(0.165, 0.11, 0.07, 1)
        local rm = f:CreateTexture(nil, "ARTWORK", nil, 2); rm:SetTexture(MEDIA .. "med_rim"); rm:SetPoint("TOPLEFT", -1, 1); rm:SetPoint("BOTTOMRIGHT", 1, -1)
        if desat then rm:SetDesaturated(true) end
        local ic = f:CreateTexture(nil, "OVERLAY"); ic:SetTexture(icon); ic:SetSize(10, 10); ic:SetPoint("CENTER"); ic:SetVertexColor(col[1], col[2], col[3])
        return ic
    end
    Item(function(f) Medal(f, MEDIA .. "med_skull", { 0.96, 0.906, 0.776 }) end, "우두머리")
    Item(function(f) Medal(f, MEDIA .. "med_star", { 0.93, 0.91, 0.87 }, true) end, "선택 · 희귀")
    Item(function(f) local t = f:CreateTexture(nil, "ARTWORK"); t:SetTexture(MEDIA .. "med_note"); t:SetAllPoints() end, "메모")
    Item(function(f) local ic = Medal(f, MEDIA .. "exit_glyph", { 0.62, 0.89, 0.75 }); ic:SetRotation(-math.pi / 2) end, "계단")
    Item(function(f) local c = f:CreateTexture(nil, "ARTWORK"); c:SetTexture(MEDIA .. "circle"); c:SetSize(8, 8); c:SetPoint("CENTER"); c:SetVertexColor(1, 0.82, 0.35) end, "템")
    Item(function(f)
        for k = 0, 1 do
            local t = f:CreateTexture(nil, "ARTWORK"); t:SetTexture(MEDIA .. "med_step"); t:SetSize(5, 10)
            t:SetPoint("CENTER", -3 + k * 6, k == 0 and -2 or 2); t:SetVertexColor(0.85, 0.45, 0.55)
        end
    end, "지금 갈 길")
    lg:SetWidth(x)
    V.legend = lg
    V.floorBtns = {}
    V:SetScript("OnSizeChanged", Fit)
    -- 경로 지도가 떠 있는 동안: 아래 세계 지도 핀(던전 입구 · 퀘스트 …)이 비쳐 보이지 않게 지도 그림판을 감추고,
    --   겹치는 좌표 알약 · "고른 퀘만" 스위치도 잠깐 숨겨요 (닫으면 그대로)
    local function Cover(on)
        local wm = WorldMapFrame
        local sc = wm.ScrollContainer
        if sc and sc.Child then sc.Child:SetAlpha(on and 0 or 1) end
        for _, f in ipairs({ wm.leelCoordsPill, wm.leelQuestOnly }) do
            if f then f:SetAlpha(on and 0 or 1); pcall(f.EnableMouse, f, not on) end
        end
    end
    V:SetScript("OnShow", function(self)
        Fit(); Paint(); Cover(true)
        -- 다른 애드온의 큰 지도 판이 위에 덮으면 그보다 위로
        C_Timer.After(0.05, function()
            if not self:IsShown() then return end
            local wm, sc = WorldMapFrame, WorldMapFrame.ScrollContainer
            local top = self:GetFrameLevel()
            for _, ch in ipairs({ wm:GetChildren() }) do
                if ch ~= self and ch:IsShown() and ch.GetFrameLevel and ch ~= wm.BorderFrame and ch ~= wm.NavBar and ch ~= sc
                    and ch ~= wm.leelQuestOnly then
                    local l, r = ch:GetLeft(), ch:GetRight()
                    local sl, sr = sc:GetLeft(), sc:GetRight()
                    if l and sl and r and sr and (r - l) > (sr - sl) * 0.6 and ch:GetFrameStrata() == self:GetFrameStrata() then
                        top = math.max(top, ch:GetFrameLevel() + 30)
                    end
                end
            end
            if top > self:GetFrameLevel() then self:SetFrameLevel(math.min(top, 9000)) end
        end)
    end)
    V:SetScript("OnHide", function() Cover(false) end)
    V:Hide()
end

-- 지도를 열 때 · 바뀔 때
local function Update(opening)
    if not WorldMapFrame or not WorldMapFrame:IsShown() then return end
    local db = DB()
    if db.droute == false then if V then V:Hide() end return end
    local key = CurrentKey() or previewKey or seenKey
    if not key or not Data() or not D.routes[key] then if V then V:Hide() end return end
    if opening and key == previewKey and key ~= CurrentKey() then opening = false end
    if opening then
        hiddenByUser = false
        openMapID = WorldMapFrame:GetMapID()
        openT = GetTime()
        -- 층: 방 이름 > 게임 지도 번호 > 다음 우두머리 층 > 첫 층
        local dg = Dungeon(key)
        local floor
        local here = RoomHere(key)
        if here then floor = here.floor end
        if not floor then
            local mid = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
            if mid and not (issecretvalue and issecretvalue(mid)) and InList(dg.floors, mid) then floor = mid end
        end
        if not floor then
            local run = Run(key)
            for _, s in ipairs(Bosses(D.routes[key])) do if not StopDone(run, s) then floor = s[2]; break end end
        end
        cur.key, cur.floor = key, floor or dg.floors[1]
    end
    if hiddenByUser then return end
    if not V then Build() end
    cur.key = key
    if not cur.floor then cur.floor = Dungeon(key).floors[1] end
    V:Show(); Fit(); Paint()
end
ns.DungeonUpdate = Update

----------------------------------------------------------------------
-- 내 위치 (던전 안 · DungeonPos.lua 의 위치 찾기)
----------------------------------------------------------------------
local LOC = ns.DungeonLocator
local me
local function MeMarker()
    if me then return me end
    me = CreateFrame("Frame", nil, V.pinLayer)
    me:SetSize(22, 22)
    me.glow = me:CreateTexture(nil, "BACKGROUND"); me.glow:SetTexture(MEDIA .. "circle"); me.glow:SetBlendMode("ADD")
    me.glow:SetPoint("CENTER"); me.glow:SetSize(52, 52); me.glow:SetVertexColor(ACC[1], ACC[2], ACC[3], 0.5)
    me.ring = me:CreateTexture(nil, "BORDER"); me.ring:SetTexture(MEDIA .. "circle"); me.ring:SetAllPoints()
    me.ring:SetVertexColor(1, 1, 1, 1)
    me.dot = me:CreateTexture(nil, "ARTWORK"); me.dot:SetTexture(MEDIA .. "circle")
    me.dot:SetPoint("TOPLEFT", 3, -3); me.dot:SetPoint("BOTTOMRIGHT", -3, 3); me.dot:SetVertexColor(ACC[1], ACC[2], ACC[3], 1)
    me.arrow = me:CreateTexture(nil, "OVERLAY"); me.arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
    me.arrow:SetPoint("CENTER"); me.arrow:SetSize(30, 30)
    me.fs = MakeFS(me, 11.5, ACC); me.fs:SetPoint("BOTTOM", me, "TOP", 0, 6); me.fs:SetText(T("나"))
    me:EnableMouse(true)
    me:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(T("내 위치"))
        GameTooltip:AddLine(self.held and T("전투 중이라 마지막 자리예요") or T("비행 조련사까지 거리로 잰 자리 (몇 야드 오차)"), 0.8, 0.75, 0.73, true)
        GameTooltip:Show()
    end)
    me:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return me
end
local function InsideMap(u, v) return u and u >= -0.02 and u <= 1.02 and v >= -0.02 and v <= 1.02 end

-- 위치 찾기가 돌아도 되는 때: 지도에 지금 들어와 있는 던전이 떠 있을 때만
if LOC then
    LOC.want = function()
        if not (V and V:IsVisible() and cur.key) then return end
        local k = CurrentKey()
        if k ~= cur.key then return end
        return k, Dungeon(k).floors
    end
end

local meT = 0
local function UpdateMe()
    if not (LOC and V and V:IsVisible() and cur.key and cur.key == CurrentKey()) then if me then me:Hide() end return end
    local x, y, held = LOC.Get(cur.key)
    if not x then if me then me:Hide() end return end
    local dg = Dungeon(cur.key)
    local u, v = LOC.ToFloor(cur.floor, x, y)
    if not InsideMap(u, v) then
        -- 다른 층에 있어요: 층을 직접 고른 지 15초 지났으면 따라가요
        local found
        for _, f in ipairs(dg.floors) do
            local fu, fv = LOC.ToFloor(f, x, y)
            if InsideMap(fu, fv) then found = f; u, v = fu, fv; break end
        end
        if not found then if me then me:Hide() end return end
        if GetTime() - (cur.manualT or -100) < 15 then if me then me:Hide() end return end
        cur.floor = found
        Paint()
    end
    if V.guess then V.guess:Hide() end   -- 진짜 자리가 있으면 「여기쯤」 짐작은 숨겨요
    local m = MeMarker()
    m:SetFrameLevel(V.pinLayer:GetFrameLevel() + 30)
    m:ClearAllPoints(); Place(m, u, v)
    m.held = held
    m:SetAlpha(held and 0.45 or 1)
    local w = D.world[cur.floor]
    local face = GetPlayerFacing and GetPlayerFacing()
    if type(face) == "number" and not (issecretvalue and issecretvalue(face)) and w and not w.f then
        m.arrow:SetRotation(face); m.arrow:Show(); m.dot:Hide()
    else
        m.arrow:Hide(); m.dot:Show()
    end
    local p = (GetTime() % 1.6) / 1.6
    m.glow:SetSize(30 + 34 * p, 30 + 34 * p); m.glow:SetAlpha((1 - p) * (held and 0.2 or 0.6))
    m:Show()
end
-- 게임이 직접 그리는 내 화살표 · 파티원 점 (UnitPositionFrame): 좌표를 애드온에 안 주고 게임이 그려 줘서 던전 안에서도 돼요
--   경로 지도 그림(cv)과 같은 칸에 그 층 지도 번호를 주면, 내가 그 층에 있을 때 화살표가 떠요
local upf, upfFloor
local function UpdateUPF()
    local show = V and V:IsVisible() and cur.key and cur.floor and cur.key == CurrentKey() and not (LeelMapDB and LeelMapDB.dpos == false)
    if not show then if upf then upf:Hide() end return end
    if not upf then
        local ok, f = pcall(CreateFrame, "UnitPositionFrame", nil, V.pinLayer, "UnitPositionFrameTemplate")
        if not ok or not f then upf = false return end
        f:SetAllPoints(cv)
        pcall(f.SetPinTexture, f, "player", "Interface\\WorldMap\\WorldMapArrow")
        pcall(f.SetPinSize, f, "player", 30)
        pcall(f.SetPinSize, f, "party", 14)
        pcall(f.SetPinSize, f, "raid", 12)
        upf = f
    end
    if upf == false then return end
    upf:SetFrameLevel(V.pinLayer:GetFrameLevel() + 31)
    if upfFloor ~= cur.floor then
        upfFloor = cur.floor
        pcall(upf.SetUiMapID, upf, cur.floor)
        if upf.SetNeedsFullUpdate then pcall(upf.SetNeedsFullUpdate, upf) end
    end
    upf:Show()
    if upf.UpdatePlayerPins then pcall(upf.UpdatePlayerPins, upf) end
end
local meFrame = CreateFrame("Frame")
meFrame:SetScript("OnUpdate", function(_, el)
    meT = meT + el
    if meT < 0.15 then return end
    meT = 0
    UpdateMe()
    UpdateUPF()
end)

-- 화면 위 작은 칸 (던전 안 · 지도를 닫았을 때): 던전 이름 · 다음 우두머리 · 근처 / 여기쯤 · 진행 칸
--   누르면 지도 · 오른쪽 클릭 = 끄기 (/르엘던전위치 막대 로 다시 켜요) · 끌어서 옮기기
local hud
local function HudBuild()
    hud = CreateFrame("Button", "LeelMap_DungeonHud", UIParent)
    hud:SetSize(260, 42); hud:SetFrameStrata("MEDIUM"); hud:SetClampedToScreen(true); hud:SetMovable(true)
    hud:RegisterForDrag("LeftButton"); hud:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local pos = DB().dhudPos
    if pos then hud:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3]) else hud:SetPoint("TOP", 0, -70) end
    hud.bg = hud:CreateTexture(nil, "BACKGROUND"); hud.bg:SetTexture(MEDIA .. "pill32"); hud.bg:SetAllPoints()
    hud.bg:SetVertexColor(INK[1], INK[2], INK[3], 0.92)
    hud.fs = MakeFS(hud, 13, { 1, 1, 1 }); hud.fs:SetPoint("TOP", 0, -7)
    hud.dots = {}
    hud:SetScript("OnDragStart", hud.StartMoving)
    hud:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, _, x, y = self:GetPoint()
        DB().dhudPos = { p, x, y }
    end)
    hud:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            DB().dhud = false; hud:Hide()
            print("|cfff2b3c2[르엘 지도]|r " .. T("던전 위 작은 칸을 껐어요 · /르엘던전위치 막대 로 다시 켜요"))
            return
        end
        if InCombatLockdown() then print("|cfff2b3c2[르엘 지도]|r " .. T("전투가 끝나면 지도를 열 수 있어요")); return end
        if ToggleWorldMap then ToggleWorldMap() elseif WorldMapFrame then WorldMapFrame:Show() end
    end)
    hud:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(T("르엘 지도 · 지금 여기쯤"))
        GameTooltip:AddLine(T("클릭: 지도 · 오른쪽 클릭: 끄기 · 끌어서 옮기기"), 0.8, 0.75, 0.73, true)
        GameTooltip:AddLine(T("근처 = 화면에 보인 몹 · 여기쯤 = 방 이름 · 칸 = 우두머리 진행 (노랑 = 지금 가는 곳)"), 0.6, 0.56, 0.55, true)
        GameTooltip:Show()
    end)
    hud:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function HudPaint()
    local key = (IsInInstance and IsInInstance()) and CurrentKey() or nil
    local want = key and DB().dhud == true and not (WorldMapFrame and WorldMapFrame:IsShown())
    if not want then if hud then hud:Hide() end return end
    local route = Data() and D.routes[key]
    local dg = Dungeon(key)
    if not (route and dg) then if hud then hud:Hide() end return end
    if not hud then HudBuild() end
    local run = Run(key)
    local bosses = Bosses(route)
    local nextIdx = NextBoss(run, bosses)
    local parts = { "|cfff2b3c2" .. Pick(dg.ko, dg.en) .. "|r" }
    local nx = nextIdx and bosses[nextIdx]
    if nx then parts[#parts + 1] = T("다음") .. " |cfff2b3c2" .. Pick(nx[5], nx[6]) .. "|r"
    elseif #bosses > 0 then parts[#parts + 1] = "|cff9fe3c0" .. T("다 잡았어요") .. "|r" end
    local near = (seen.key == key and seen.s and GetTime() - seen.t < 30) and seen.s or nil
    if near then parts[#parts + 1] = "|cffffd36b" .. T("근처") .. " " .. Pick(near[5], near[6]) .. "|r"
    else local rm = RoomHere(key); if rm then parts[#parts + 1] = "|cffffd36b" .. T("여기쯤") .. " " .. rm.name .. "|r" end end
    hud.fs:SetText(table.concat(parts, "  |cff8a7a76·|r  "))
    -- 우두머리 진행 칸
    local n = #bosses
    local dw, gap = 18, 4
    for i = 1, math.max(n, #hud.dots) do
        local d = hud.dots[i]
        if i <= n then
            if not d then d = hud:CreateTexture(nil, "ARTWORK"); d:SetTexture(MEDIA .. "pill22"); d:SetSize(dw, 6); hud.dots[i] = d end
            d:ClearAllPoints(); d:SetPoint("BOTTOMLEFT", hud, "BOTTOM", -((n * dw + (n - 1) * gap) / 2) + (i - 1) * (dw + gap), 7)
            if StopDone(run, bosses[i]) then d:SetVertexColor(ACC[1], ACC[2], ACC[3], 1)
            elseif i == nextIdx then d:SetVertexColor(1, 0.83, 0.42, 1)
            else d:SetVertexColor(0.3, 0.24, 0.23, 1) end
            d:Show()
        elseif d then d:Hide() end
    end
    hud:SetWidth(math.max(160, hud.fs:GetStringWidth() + 40, n * (dw + gap) + 30))
    hud:Show()
end
C_Timer.NewTicker(1, function() local ok = pcall(HudPaint); if not ok and hud then hud:Hide() end end)

-- 던전 진행 카드 (오른쪽): 우두머리 목록 · 잡은 시간 · 다음 우두머리 (노란 줄) · 근처 꼬리표 · 걸린 시간
--   머리줄 클릭 = 접기/펴기 · 끌어서 옮기기 · 오른쪽 클릭 = 끄기 (/르엘던전위치 카드 로 다시 켜요)
local YEL = { 1, 0.85, 0.42 }
local function Clock(sec)
    sec = math.max(0, math.floor(sec or 0))
    local h, m, x = math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60
    if h > 0 then return string.format("%d:%02d:%02d", h, m, x) end
    return string.format("%d:%02d", m, x)
end
local function KillAt(run, bs)
    if not (run.kt and bs[9]) then return end
    for _, e in ipairs(bs[9]) do if run.kt[e] then return run.kt[e] end end
end
local function Flat(f, edge, ea)
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -7); bg:SetAllPoints(); bg:SetColorTexture(0.055, 0.047, 0.065, 0.92)
    local function L(p1, p2, w, h)
        local t = f:CreateTexture(nil, "BORDER"); t:SetColorTexture(edge[1], edge[2], edge[3], ea)
        t:SetPoint(p1); t:SetPoint(p2); if w then t:SetWidth(w) else t:SetHeight(h) end
    end
    L("TOPLEFT", "TOPRIGHT", nil, 1); L("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
    L("TOPLEFT", "BOTTOMLEFT", 1); L("TOPRIGHT", "BOTTOMRIGHT", 1)
    local acc = f:CreateTexture(nil, "ARTWORK", nil, 7); acc:SetColorTexture(edge[1], edge[2], edge[3], 1)
    acc:SetPoint("TOPLEFT", 0, 0); acc:SetPoint("BOTTOMLEFT", 0, 0); acc:SetWidth(2)
end
local card
local CARD_W, ROW_H = 250, 22
local function CardBuild()
    card = CreateFrame("Frame", "LeelMap_DungeonCard", UIParent)
    card:SetSize(CARD_W, 60); card:SetFrameStrata("MEDIUM"); card:SetClampedToScreen(true); card:SetMovable(true)
    local pos = DB().dcardPos
    if pos then card:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3]) else card:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -250) end
    Flat(card, ACC, 0.22)
    -- 머리줄
    local hd = CreateFrame("Button", nil, card)
    hd:SetPoint("TOPLEFT", 0, 0); hd:SetPoint("TOPRIGHT", 0, 0); hd:SetHeight(30)
    hd:RegisterForDrag("LeftButton"); hd:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    card.name = MakeFS(hd, 14, ACC); card.name:SetPoint("LEFT", 12, -1)
    card.clock = MakeFS(hd, 13, YEL); card.clock:SetPoint("RIGHT", -12, -1)
    card.count = MakeFS(hd, 12, { 0.6, 0.56, 0.62 }); card.count:SetPoint("RIGHT", card.clock, "LEFT", -8, 0)
    hd:SetScript("OnDragStart", function() card:StartMoving() end)
    hd:SetScript("OnDragStop", function()
        card:StopMovingOrSizing()
        local p, _, _, x, y = card:GetPoint()
        DB().dcardPos = { p, x, y }
    end)
    hd:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            DB().dcard = false; card:Hide()
            print("|cfff2b3c2[르엘 지도]|r " .. T("진행 카드를 껐어요 · /르엘던전위치 카드 로 다시 켜요"))
            return
        end
        DB().dcardMin = not DB().dcardMin
        ns.DungeonCardPaint()
    end)
    hd:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(T("르엘 지도 · 던전 진행"))
        GameTooltip:AddLine(T("클릭: 접기 · 펴기 · 끌어서 옮기기 · 오른쪽 클릭: 끄기"), 0.8, 0.75, 0.73, true)
        GameTooltip:AddLine(T("노란 줄 = 다음 우두머리 · 근처 = 이름판이 보인 우두머리 · 시간 = 들어온 뒤 잡은 때"), 0.6, 0.56, 0.55, true)
        GameTooltip:Show()
    end)
    hd:SetScript("OnLeave", function() GameTooltip:Hide() end)
    card.rows = {}
end
local function CardRow(i)
    local r = card.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, card)
    r:SetSize(CARD_W - 12, ROW_H)
    r.hl = r:CreateTexture(nil, "BACKGROUND", nil, 1); r.hl:SetTexture(MEDIA .. "pill22"); r.hl:SetAllPoints()
    r.hl:SetVertexColor(YEL[1], YEL[2], YEL[3], 0.13)
    r.dot = r:CreateTexture(nil, "ARTWORK"); r.dot:SetTexture(MEDIA .. "circle"); r.dot:SetSize(18, 18); r.dot:SetPoint("LEFT", 6, 0)
    r.ring = r:CreateTexture(nil, "ARTWORK", nil, 1); r.ring:SetTexture(MEDIA .. "circle"); r.ring:SetSize(14, 14); r.ring:SetPoint("CENTER", r.dot)
    r.num = r:CreateFontString(nil, "OVERLAY"); r.num:SetFont(NUM, 13, ""); r.num:SetPoint("CENTER", r.dot, "CENTER", 0, 0)
    r.name = MakeFS(r, 13); r.name:SetPoint("LEFT", r.dot, "RIGHT", 8, 0); r.name:SetJustifyH("LEFT")
    r.strike = r:CreateTexture(nil, "OVERLAY"); r.strike:SetColorTexture(0.55, 0.52, 0.6, 0.8); r.strike:SetHeight(1)
    r.strike:SetPoint("LEFT", r.name, "LEFT", -1, 0)
    r.right = MakeFS(r, 12); r.right:SetPoint("RIGHT", -8, 0)
    r.tagbg = r:CreateTexture(nil, "ARTWORK"); r.tagbg:SetTexture(MEDIA .. "pill22")
    r.tagbg:SetPoint("TOPLEFT", r.right, "TOPLEFT", -6, 3); r.tagbg:SetPoint("BOTTOMRIGHT", r.right, "BOTTOMRIGHT", 6, -3)
    r.tagbg:SetVertexColor(YEL[1], YEL[2], YEL[3], 0.2)
    r:SetScript("OnEnter", function(self)
        local bs = self.bs
        if not bs then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(Pick(bs[5], bs[6]))
        local note = Pick(bs[7], bs[8])
        if note and note ~= "" then GameTooltip:AddLine(note, 0.85, 0.8, 0.78, true) end
        GameTooltip:AddLine(T("클릭: 지도 열기"), 0.6, 0.56, 0.55)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function()
        if InCombatLockdown() then print("|cfff2b3c2[르엘 지도]|r " .. T("전투가 끝나면 지도를 열 수 있어요")); return end
        if ToggleWorldMap then ToggleWorldMap() elseif WorldMapFrame then WorldMapFrame:Show() end
    end)
    card.rows[i] = r
    return r
end
function ns.DungeonCardPaint()
    local key = (IsInInstance and IsInInstance()) and CurrentKey() or nil
    if not key or DB().dcard == false then if card then card:Hide() end return end
    local route = Data() and D.routes[key]
    local dg = Dungeon(key)
    if not (route and dg) then if card then card:Hide() end return end
    local bosses = Bosses(route)
    if #bosses == 0 then if card then card:Hide() end return end
    if not card then CardBuild() end
    local run = Run(key)
    run.t0 = run.t0 or time()
    run.t = time()   -- 던전 안에 있는 동안 「마지막으로 본 때」
    local nextIdx = NextBoss(run, bosses)
    local near = (seen.key == key and seen.s and GetTime() - seen.t < 30) and seen.s or nil
    local doneN = 0
    for _, bs in ipairs(bosses) do if StopDone(run, bs) then doneN = doneN + 1 end end
    card.name:SetText(Pick(dg.ko, dg.en))
    card.clock:SetText(Clock(time() - run.t0))
    card.count:SetText(doneN .. " / " .. #bosses)
    local min = DB().dcardMin
    local y = -30
    for i = 1, math.max(#bosses, #card.rows) do
        local r = (i <= #bosses) and CardRow(i) or card.rows[i]
        if i > #bosses or min then
            if r then r:Hide() end
        else
            local bs = bosses[i]
            r.bs = bs
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", card, "TOPLEFT", 6, y); y = y - ROW_H - 2
            r.num:SetText(i)
            r.name:SetText(Pick(bs[5], bs[6]))
            r.name:SetWidth(0)
            local nw = math.min(r.name:GetStringWidth(), CARD_W - 110)
            r.name:SetWidth(nw); r.name:SetWordWrap(false)
            local done = StopDone(run, bs)
            r.hl:Hide(); r.tagbg:Hide(); r.strike:Hide(); r.ring:Hide(); r.right:SetText("")
            if done then
                r.dot:SetVertexColor(ACC[1], ACC[2], ACC[3], 1); r.num:SetTextColor(0.16, 0.1, 0.12)
                r.name:SetTextColor(0.55, 0.52, 0.6)
                r.strike:SetWidth(nw + 2); r.strike:Show()
                local at = KillAt(run, bs)
                if at then r.right:SetText(Clock(at - run.t0)) end
                r.right:SetTextColor(0.55, 0.52, 0.6)
            elseif i == nextIdx then
                r.hl:Show()
                r.dot:SetVertexColor(YEL[1], YEL[2], YEL[3], 1); r.num:SetTextColor(0.16, 0.14, 0.06)
                r.name:SetTextColor(YEL[1], YEL[2], YEL[3])
                if near == bs then r.right:SetText(T("근처")); r.right:SetTextColor(YEL[1], YEL[2], YEL[3]); r.tagbg:Show()
                else r.right:SetText(T("다음")); r.right:SetTextColor(YEL[1], YEL[2], YEL[3], 0.75) end
            else
                r.dot:SetVertexColor(0.43, 0.4, 0.47, 1)
                r.ring:SetVertexColor(0.07, 0.06, 0.09, 1); r.ring:Show()
                r.num:SetTextColor(0.62, 0.58, 0.66)
                r.name:SetTextColor(0.85, 0.82, 0.88)
                if near == bs then r.right:SetText(T("근처")); r.right:SetTextColor(YEL[1], YEL[2], YEL[3]); r.tagbg:Show() end
            end
            r:Show()
        end
    end
    card:SetHeight(min and 30 or (-y + 6))
    card:Show()
end
C_Timer.NewTicker(1, function() local ok = pcall(ns.DungeonCardPaint); if not ok and card then card:Hide() end end)

-- 처치 알림 (위 가운데, 8초): 「X 처치 · 시간 · n / 7」 · 「다음 · Y」 · 메모 한 줄 · 잡은 곳 → 다음 우두머리 길 그림
--   + 이름판이 보이면 「근처 · 이름」 작은 알림 (4초)
local toast, near
local TH_W, TH_H = 132, 84
local function ToastBuild()
    toast = CreateFrame("Button", "LeelMap_DungeonToast", UIParent)
    toast:SetSize(400, 100); toast:SetFrameStrata("HIGH"); toast:SetClampedToScreen(true); toast:SetMovable(true)
    local pos = DB().dtoastPos
    if pos then toast:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3]) else toast:SetPoint("TOP", UIParent, "TOP", 0, -110) end
    toast:RegisterForDrag("LeftButton"); toast:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    toast:SetScript("OnDragStart", toast.StartMoving)
    toast:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, _, x, y = self:GetPoint()
        DB().dtoastPos = { p, x, y }
    end)
    toast:SetScript("OnClick", function(self, btn)
        self:Hide()
        if btn == "LeftButton" and not InCombatLockdown() and ToggleWorldMap then ToggleWorldMap() end
    end)
    Flat(toast, YEL, 0.3)
    -- 길 그림 (지도 그림을 잘라서)
    toast.th = CreateFrame("Frame", nil, toast)
    toast.th:SetSize(TH_W, TH_H); toast.th:SetPoint("LEFT", 10, 0)
    pcall(toast.th.SetClipsChildren, toast.th, true)
    toast.thbg = toast.th:CreateTexture(nil, "BACKGROUND", nil, -8); toast.thbg:SetAllPoints(); toast.thbg:SetColorTexture(0.23, 0.2, 0.14, 1)
    toast.cv = CreateFrame("Frame", nil, toast.th)
    toast.tex, toast.dots = {}, {}
    toast.k = MakeFS(toast, 12, ACC); toast.k:SetPoint("TOPLEFT", toast.th, "TOPRIGHT", 14, -2); toast.k:SetJustifyH("LEFT")
    toast.nb = MakeFS(toast, 16, YEL); toast.nb:SetPoint("TOPLEFT", toast.k, "BOTTOMLEFT", 0, -5); toast.nb:SetJustifyH("LEFT")
    toast.note = MakeFS(toast, 11, { 0.62, 0.58, 0.66 }); toast.note:SetPoint("TOPLEFT", toast.nb, "BOTTOMLEFT", 0, -5)
    toast.note:SetWidth(234); toast.note:SetJustifyH("LEFT"); pcall(toast.note.SetMaxLines, toast.note, 2)
    toast.bar = toast:CreateTexture(nil, "ARTWORK"); toast.bar:SetColorTexture(1, 1, 1, 1); toast.bar:SetHeight(2)
    toast.bar:SetPoint("BOTTOMLEFT", toast.th, "BOTTOMRIGHT", 14, 2); toast.bar:SetVertexColor(YEL[1], YEL[2], YEL[3], 1)
    toast:SetScript("OnUpdate", function(self, el)
        self.left = (self.left or 0) - el
        if self.left <= 0 then self:Hide(); return end
        self.bar:SetWidth(math.max(1, 234 * self.left / 8))
        self:SetAlpha(math.min(1, self.left / 0.8, (8 - self.left) / 0.25))
    end)
end
local function ThumbTex(i, layer, sub)
    local t = toast.tex[i]
    if not t then t = toast.cv:CreateTexture(nil, layer or "BACKGROUND"); toast.tex[i] = t end
    t:SetDrawLayer(layer or "BACKGROUND", sub or 0); t:ClearAllPoints(); t:SetTexCoord(0, 1, 0, 1); t:SetVertexColor(1, 1, 1, 1); t:Show()
    return t
end
local function ThumbDot(i)
    local d = toast.dots[i]
    if not d then
        d = CreateFrame("Frame", nil, toast.cv); d:SetSize(18, 18)
        d.t = d:CreateTexture(nil, "ARTWORK"); d.t:SetTexture(MEDIA .. "circle"); d.t:SetAllPoints()
        d.fs = d:CreateFontString(nil, "OVERLAY"); d.fs:SetFont(NUM, 12, ""); d.fs:SetPoint("CENTER", 0, 0)
        toast.dots[i] = d
    end
    d.fs:SetText(""); d:ClearAllPoints(); d:Show()
    return d
end
-- lb (잡은 우두머리) → nb (다음) 를 가운데 두고 지도 그림을 잘라 그려요
local function DrawThumb(key, route, bosses, lb, nb, nbIdx)
    for _, t in ipairs(toast.tex) do t:Hide() end
    for _, d in ipairs(toast.dots) do d:Hide() end
    local floor = (nb or lb)[2]
    local a = (lb and lb[2] == floor) and lb or nil
    local x0, x1, y0, y1 = nb[3], nb[3], nb[4], nb[4]
    if a then x0, x1, y0, y1 = math.min(x0, a[3]), math.max(x1, a[3]), math.min(y0, a[4]), math.max(y1, a[4]) end
    local cx, cy = (x0 + x1) / 2 * MAP_W, (y0 + y1) / 2 * MAP_H
    local bw, bh = (x1 - x0) * MAP_W + 70, (y1 - y0) * MAP_H + 60
    local sc = math.min(TH_W / bw, TH_H / bh, 0.75)
    sc = math.max(sc, TH_W / MAP_W)
    toast.cv:SetSize(MAP_W * sc, MAP_H * sc)
    toast.cv:ClearAllPoints(); toast.cv:SetPoint("TOPLEFT", toast.th, "TOPLEFT", TH_W / 2 - cx * sc, -(TH_H / 2 - cy * sc))
    local n = 0
    local info = D.floors[floor]
    if info and info.tiles then
        for i = 1, 12 do
            local row, col = math.floor((i - 1) / 4), (i - 1) % 4
            local w = math.min(TILE, MAP_W - col * TILE)
            local h = math.min(TILE, MAP_H - row * TILE)
            n = n + 1; local t = ThumbTex(n, "BACKGROUND", 0)
            t:SetTexture(info.tiles[i]); t:SetSize(w * sc, h * sc)
            t:SetPoint("TOPLEFT", toast.cv, "TOPLEFT", col * TILE * sc, -row * TILE * sc)
            t:SetTexCoord(0, w / TILE, 0, h / TILE)
        end
    elseif info and info.mm then
        for _, p in ipairs(info.mm) do
            n = n + 1; local t = ThumbTex(n, "BACKGROUND", math.max(-7, math.min(7, (p[14] or 0) + 1)))
            t:SetTexture(p[1]); t:SetSize(p[4] * sc, p[5] * sc)
            t:SetPoint("TOPLEFT", toast.cv, "TOPLEFT", p[2] * sc, -p[3] * sc)
            t:SetTexCoord(p[6], p[7], p[8], p[9], p[10], p[11], p[12], p[13])
        end
    end
    -- 점선: 잡은 곳 → 다음
    if a then
        local ax, ay, bx, by = a[3] * MAP_W * sc, a[4] * MAP_H * sc, nb[3] * MAP_W * sc, nb[4] * MAP_H * sc
        local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
        local k = math.floor(len / 8)
        for j = 1, k - 1 do
            local f = j / k
            n = n + 1; local t = ThumbTex(n, "ARTWORK", 0)
            t:SetTexture(MEDIA .. "circle"); t:SetSize(4, 4); t:SetVertexColor(YEL[1], YEL[2], YEL[3], 0.95)
            t:SetPoint("CENTER", toast.cv, "TOPLEFT", ax + (bx - ax) * f, -(ay + (by - ay) * f))
        end
    end
    -- 우두머리 점 (이 층)
    local m = 0
    local run = Run(key)
    for i, bs in ipairs(bosses) do
        if bs[2] == floor then
            m = m + 1; local d = ThumbDot(m)
            d:SetPoint("CENTER", toast.cv, "TOPLEFT", bs[3] * MAP_W * sc, -bs[4] * MAP_H * sc)
            d.fs:SetText(i)
            if bs == nb then d:SetSize(20, 20); d.t:SetVertexColor(YEL[1], YEL[2], YEL[3], 1); d.fs:SetTextColor(0.16, 0.14, 0.06); d:SetFrameLevel(toast.cv:GetFrameLevel() + 3)
            elseif StopDone(run, bs) then d:SetSize(16, 16); d.t:SetVertexColor(ACC[1], ACC[2], ACC[3], 1); d.fs:SetTextColor(0.16, 0.1, 0.12); d:SetFrameLevel(toast.cv:GetFrameLevel() + 2)
            else d:SetSize(14, 14); d.t:SetVertexColor(0.16, 0.15, 0.19, 0.9); d.fs:SetTextColor(0.75, 0.72, 0.8); d:SetFrameLevel(toast.cv:GetFrameLevel() + 1) end
        end
    end
end
local function ShortNote(t)
    if type(t) ~= "string" or t == "" then return "" end
    local cut = t:find("[%.;:]")
    if cut and cut > 12 then t = t:sub(1, cut - 1) end
    return t
end
function ns.DungeonKillToast(key, encID, test)
    if DB().dtoast == false and not test then return end
    local route = Data() and D.routes[key]
    if not route then return end
    local bosses = Bosses(route)
    local run = Run(key)
    local kb, ki
    for i, bs in ipairs(bosses) do
        if bs[9] then for _, e in ipairs(bs[9]) do if e == encID then kb, ki = bs, i end end end
    end
    if not kb then return end   -- 곁 우두머리 (가즈릴라 등) 는 알림 없이
    if not toast then ToastBuild() end
    local fake
    if test and not StopDone(run, kb) then fake = kb[9][1]; run.done[fake] = true; run.lastEnc0 = run.lastEnc; run.lastEnc = fake end
    local doneN = 0
    for _, bs in ipairs(bosses) do if StopDone(run, bs) then doneN = doneN + 1 end end
    local at = KillAt(run, kb)
    local tm = (at and run.t0) and (" · " .. Clock(at - run.t0)) or ""
    toast.k:SetText(Pick(kb[5], kb[6]) .. " " .. T("처치") .. tm .. " · " .. doneN .. "/" .. #bosses)
    local ni = NextBoss(run, bosses)
    local nb = ni and bosses[ni]
    if nb then
        toast.nb:SetText("|cffb8b0c4" .. T("다음") .. "|r  " .. Pick(nb[5], nb[6]))
        toast.note:SetText(ShortNote(Pick(nb[7], nb[8])) ~= "" and ShortNote(Pick(nb[7], nb[8])) or T("지도에 길이 그려져 있어요"))
        toast.th:Show()
        DrawThumb(key, route, bosses, kb, nb, ni)
        toast.k:ClearAllPoints(); toast.k:SetPoint("TOPLEFT", toast.th, "TOPRIGHT", 14, -2)
        toast.bar:ClearAllPoints(); toast.bar:SetPoint("BOTTOMLEFT", toast.th, "BOTTOMRIGHT", 14, 2)
        toast:SetSize(400, 100)
    else
        toast.nb:SetText("|cff9fe3c0" .. T("다 잡았어요") .. "|r")
        toast.note:SetText(Clock(time() - (run.t0 or time())) .. " " .. T("걸렸어요"))
        toast.th:Hide()
        toast.k:ClearAllPoints(); toast.k:SetPoint("TOPLEFT", 16, -12)
        toast.bar:ClearAllPoints(); toast.bar:SetPoint("BOTTOMLEFT", 16, 8)
        toast:SetSize(300, 84)
    end
    if fake then run.done[fake] = nil; run.lastEnc = run.lastEnc0; run.lastEnc0 = nil end
    toast.left = 8
    toast:SetAlpha(0); toast:Show()
    if near then near:Hide() end
end
local nearLast = {}
function ns.DungeonNearToast(key, st)
    if DB().dtoast == false or not st or st[1] == "rare" then return end
    if not (IsInInstance and IsInInstance()) then return end
    if StopDone(Run(key), st) then return end
    if toast and toast:IsShown() then return end
    if nearLast[st] and GetTime() - nearLast[st] < 90 then return end
    nearLast[st] = GetTime()
    if not near then
        near = CreateFrame("Frame", "LeelMap_DungeonNear", UIParent)
        near:SetSize(200, 28); near:SetFrameStrata("HIGH")
        near:SetPoint("TOP", UIParent, "TOP", 0, -250)
        near.bg = near:CreateTexture(nil, "BACKGROUND"); near.bg:SetTexture(MEDIA .. "pill32"); near.bg:SetAllPoints()
        near.bg:SetVertexColor(0.055, 0.045, 0.07, 0.85)
        near.rim = near:CreateTexture(nil, "BORDER"); near.rim:SetTexture(MEDIA .. "pill22rim"); near.rim:SetAllPoints()
        near.rim:SetVertexColor(YEL[1], YEL[2], YEL[3], 0.45)
        near.fs = MakeFS(near, 14); near.fs:SetPoint("CENTER", 0, 0)
        near:SetScript("OnUpdate", function(self, el)
            self.left = (self.left or 0) - el
            if self.left <= 0 then self:Hide(); return end
            self:SetAlpha(math.min(1, self.left / 0.6, (4 - self.left) / 0.2))
        end)
    end
    near.fs:SetText("|cffffd96b" .. T("근처") .. "|r  ·  " .. Pick(st[5], st[6]))
    near:SetWidth(near.fs:GetStringWidth() + 40)
    near.left = 4; near:SetAlpha(0); near:Show()
end

SLASH_LEELDPOS1 = "/르엘던전위치"
SLASH_LEELDPOS2 = "/leeldpos"
SlashCmdList.LEELDPOS = function(msg)
    if not LOC then return end
    msg = (msg or ""):lower()
    if msg == "카드" or msg == "card" then
        if DB().dcard == false then DB().dcard = nil else DB().dcard = false end
        print("|cfff2b3c2[르엘 지도]|r " .. (DB().dcard == false and T("던전 진행 카드: 꺼짐") or T("던전 진행 카드: 켜짐")))
        if ns.DungeonCardPaint then ns.DungeonCardPaint() end
    elseif msg == "새판" or msg == "new" then
        DB().drun = nil
        local key = CurrentKey()
        if key then Run(key) end
        print("|cfff2b3c2[르엘 지도]|r " .. T("던전 기록을 새로 시작했어요 (잡은 우두머리 · 시간)"))
        if ns.DungeonCardPaint then ns.DungeonCardPaint() end
        if V and V:IsShown() then Paint() end
    elseif msg == "알림" or msg == "toast" then
        if DB().dtoast == false then DB().dtoast = nil else DB().dtoast = false end
        print("|cfff2b3c2[르엘 지도]|r " .. (DB().dtoast == false and T("처치 알림: 꺼짐") or T("처치 알림: 켜짐")))
    elseif msg == "알림시험" or msg == "toasttest" then
        local key = CurrentKey() or "zulfarrak"
        local route = Data() and D.routes[key]
        local b = route and Bosses(route)
        if b and b[1] and b[1][9] then ns.DungeonKillToast(key, b[1][9][1], true) end
    elseif msg == "막대" or msg == "bar" then
        DB().dhud = not (DB().dhud == true)
        print("|cfff2b3c2[르엘 지도]|r " .. (DB().dhud ~= true and T("던전 위 작은 칸: 꺼짐") or T("던전 위 작은 칸: 켜짐")))
        HudPaint()
    elseif msg == "끄기" or msg == "off" then LeelMapDB = LeelMapDB or {}; LeelMapDB.dpos = false; print("|cfff2b3c2[르엘 지도]|r " .. T("던전 내 위치: 꺼짐"))
    elseif msg == "켜기" or msg == "on" then LeelMapDB = LeelMapDB or {}; LeelMapDB.dpos = nil; LOC.Reset(); print("|cfff2b3c2[르엘 지도]|r " .. T("던전 내 위치: 켜짐"))
    else
        local u = (upf == nil and "아직") or (upf == false and "못 만듦") or ((upf:IsShown() and "보임" or "숨김") .. " · 층 " .. tostring(upfFloor) .. " · 지도 " .. tostring(cur.key) .. "/" .. tostring(CurrentKey()))
        print("|cfff2b3c2[르엘 지도]|r " .. T("던전 내 위치") .. ": " .. LOC.Describe() .. " · 게임 화살표: " .. u)
    end
end

-- 던전 밖에서 던전 지도를 볼 때: 게임 지도가 던전 층으로 바뀌었거나 OpenMap 이 던전 지도를 띄우면 → 그 던전 경로
local function Trim(t) return (t:gsub("^%s+", ""):gsub("%s+$", "")) end
local function NameKey(nm)
    if type(nm) ~= "string" or nm == "" or not Data() then return end
    if issecretvalue and issecretvalue(nm) then return end
    nm = Trim(nm:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    for _, d in ipairs(D.dungeons) do if d.ko == nm or d.en == nm then return d.key end end
    -- OpenMap 카드: "검은바위 첨탑 (Lower Blackrock Spire)" · 길면 끝이 "..." 로 잘려요
    local ko, en = nm:match("^(.-)%s*%((.*)$")
    if en then
        en = Trim(en:gsub("%)%s*$", ""):gsub("%.%.%.$", ""):gsub("…$", "")):lower()
        if #en >= 4 then
            for _, d in ipairs(D.dungeons) do
                local de = d.en:lower()
                if de == en or de:sub(1, #en) == en then return d.key end
            end
            -- 영어 이름 앞의 "The " 같은 차이: 포함으로 한 번 더
            for _, d in ipairs(D.dungeons) do if d.en:lower():find(en, 1, true) then return d.key end end
        end
        ko = Trim(ko)
        for _, d in ipairs(D.dungeons) do if d.ko == ko then return d.key end end
        -- 한국어 이름이 앞부분만 같을 때 (검은바위 첨탑 → 하층 · 상층): 하나뿐이면 그것
        local hit
        for _, d in ipairs(D.dungeons) do
            if d.ko:sub(1, #ko) == ko then if hit then hit = nil; break end hit = d.key end
        end
        return hit
    end
end
local function FloorKey(mid)
    if not mid or not Data() then return end
    for _, d in ipairs(D.dungeons) do if InList(d.floors, mid) then return d.key, mid end end
end
-- OpenMap 이 필드에서 던전 입구를 눌렀을 때 띄우는 작은 카드 ("통곡의 동굴  15-24") 찾기
local omCard
local function FindCard()
    if omCard then return omCard end
    for _, c in ipairs({ WorldMapFrame:GetChildren() }) do
        if type(c) == "table" and c.title and c.close and c.back and c.title.GetText then omCard = c; return c end
    end
end
local function TextKey(t)
    if type(t) ~= "string" or (issecretvalue and issecretvalue(t)) then return end
    t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    for part in (t .. ","):gmatch("([^,]+),") do
        local nm = part:gsub("%s+%d+%s*%-%s*%d+%s*$", "")
        local k = NameKey(nm)
        if k then return k end
    end
end
-- 지도 위에 떠 있는 작은 이름표 (OpenMap 입구 카드 · 다른 애드온 알림) 글자에서 던전 이름 찾기
local function ScanKey(f, depth)
    for _, r in ipairs({ f:GetRegions() }) do
        if r.GetText and r:IsVisible() then
            local k = TextKey(r:GetText())
            if k then return k end
        end
    end
    if depth > 0 then
        for _, c in ipairs({ f:GetChildren() }) do
            if c ~= V and c:IsVisible() and c ~= WorldMapFrame.ScrollContainer then
                local k = ScanKey(c, depth - 1)
                if k then return k end
            end
        end
    end
end
local scanT, scanKey = 0, nil
local function CardKey()
    local c = FindCard()
    if c and c:IsVisible() and c.title and c.title:IsVisible() then
        local k = TextKey(c.title:GetText())
        if k then return k end
    end
    if GetTime() - scanT < 1 then return scanKey end
    scanT, scanKey = GetTime(), nil
    for _, ch in ipairs({ WorldMapFrame:GetChildren() }) do
        if ch ~= V and ch:IsVisible() and ch ~= WorldMapFrame.ScrollContainer then
            local k = ScanKey(ch, 2)
            if k then scanKey = k; return k end
        end
    end
    -- 지도 위에 붙은 입구 카드 (지도 그림 안쪽): "스트라솔름  58-60" 처럼 레벨 범위가 붙은 글자만
    local sc = WorldMapFrame.ScrollContainer
    local child = sc and sc.Child
    if child then
        for _, ch in ipairs({ child:GetChildren() }) do
            if ch:IsVisible() then
                for _, r in ipairs({ ch:GetRegions() }) do
                    if r.GetText and r:IsVisible() then
                        local t = r:GetText()
                        if type(t) == "string" and not (issecretvalue and issecretvalue(t)) and t:find("%d+%s*%-%s*%d+%s*$") and t:find("%S%s+%d") then
                            local k = TextKey(t)
                            if k then scanKey = k; return k end
                        end
                    end
                end
            end
        end
    end
end
local watch = CreateFrame("Frame")
local wt = 0
watch:SetScript("OnUpdate", function(_, el)
    wt = wt + el
    if wt < 0.3 then return end
    wt = 0
    if not WorldMapFrame or not WorldMapFrame:IsShown() or CurrentKey() or previewKey then return end
    if DB().droute == false then return end
    local key, floor
    local omv = _G.OpenMapDungeonView
    if omv and omv:IsVisible() and omv.where and omv.where.GetText then key = NameKey(omv.where:GetText()) end
    if not key then key, floor = FloorKey(WorldMapFrame:GetMapID()) end
    if not key then key = CardKey() end
    if key ~= seenKey then
        seenKey = key
        if key and D.routes[key] then
            hiddenByUser = false
            if not V then Build() end
            cur.key, cur.floor = key, floor or Dungeon(key).floors[1]
            openMapID = nil
            V:Show(); Fit(); Paint()
        elseif V and V:IsShown() then
            V:Hide()
        end
    elseif key and floor and V and V:IsShown() and cur.floor ~= floor then
        cur.floor = floor; Paint()
    end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
C_Timer.NewTicker(3, OutsideMark)
ev:RegisterEvent("ENCOUNTER_END")
ev:RegisterEvent("BOSS_KILL")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_INDOORS")
ev:RegisterEvent("ZONE_CHANGED")
ev:RegisterEvent("GROUP_LEFT")
ev:RegisterEvent("CHAT_MSG_SYSTEM")
-- "○○ 인스턴스가 초기화되었습니다" 글을 찾는 틀 (게임 문구에서 만들어요)
local resetPat
do
    local t = _G.INSTANCE_RESET_SUCCESS
    if type(t) == "string" then resetPat = "^" .. t:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", ".+") .. "$" end
end
ev:SetScript("OnEvent", function(_, e, a1, _, _, _, a5)
    ckT = 0   -- 지역이 바뀌면 지금 던전을 다시 찾아요
    if e == "PLAYER_ENTERING_WORLD" or e == "ZONE_CHANGED" or e == "ZONE_CHANGED_INDOORS" then
        if not IsInInstance() then DB().wingPick = nil; DB().enterT = nil; OutsideMark()
        elseif e == "PLAYER_ENTERING_WORLD" and not DB().enterT then DB().enterT = time() end
    end
    if e == "PLAYER_LOGIN" then
        if ns.ApplyOpenMapDungeons then ns.ApplyOpenMapDungeons() end
        if WorldMapFrame then
            WorldMapFrame:HookScript("OnShow", function() ckT = 0; C_Timer.After(0, function() Update(true) end) end)
            WorldMapFrame:HookScript("OnHide", function() previewKey = nil; seenKey = nil; cur.star, cur.starKey = nil, nil; if V then V:Hide() end end)
            -- 다른 지역으로 넘겨 보면 경로 지도는 비켜요 (다시 열면 또 떠요)
            hooksecurefunc(WorldMapFrame, "OnMapChanged", function()
                if not (V and V:IsShown() and openMapID and WorldMapFrame:GetMapID() ~= openMapID) then return end
                -- 연 직후(1.5초 안) 다른 애드온(던전 도감 등)이 지도를 바꾼 거면: 비키지 말고 경로 지도를 지켜요
                if openT and GetTime() - openT < 1.5 then openMapID = WorldMapFrame:GetMapID(); return end
                V:Hide(); hiddenByUser = true
            end)
        end
    elseif e == "ENCOUNTER_END" or e == "BOSS_KILL" then
        local id = a1
        local ok = (e == "BOSS_KILL") or (a5 == 1)
        if not ok or not id or (issecretvalue and issecretvalue(id)) then return end
        local key = CurrentKey()
        if not key then return end
        local run = Run(key)
        run.done[id] = true; run.t = time()
        run.lastEnc, run.lastT = id, time()   -- 「지금 여기쯤」: 마지막으로 잡은 우두머리 자리에서 다음으로
        run.kt = run.kt or {}; if not run.kt[id] then run.kt[id] = time() end
        if V and V:IsShown() then Paint() end
        if ns.DungeonKillToast then pcall(ns.DungeonKillToast, key, id) end
        if ns.DungeonCardPaint then pcall(ns.DungeonCardPaint) end
    elseif e == "GROUP_LEFT" then
        -- 파티를 떠나면 그 판은 끝: 다음에 들어가면 새 판 (같은 던전이어도)
        if DB().drun then DB().drun.stale = true end
    elseif e == "CHAT_MSG_SYSTEM" then
        if resetPat and type(a1) == "string" and not (issecretvalue and issecretvalue(a1)) and a1:find(resetPat) then
            DB().drun = nil
            if V and V:IsShown() then Paint() end
        end
    elseif e == "PLAYER_ENTERING_WORLD" then
        -- 다른 던전에 들어가거나 · 파티를 떠났다 오거나 · 오래 지나면 새 판
        local key = CurrentKey()
        if key then
            local r = DB().drun
            -- 던전 밖에 30분 넘게 있었으면 새 판 (던전 안에 있는 동안은 진행 카드가 1초마다 r.t 를 새로 적어요)
            if r and (r.key ~= key or r.stale or (time() - (r.t or 0)) > 30 * 60) then DB().drun = nil end
            local rr = Run(key)
            -- 아직 아무도 안 잡았으면 시계는 지금부터
            if not next(rr.done) then rr.t0 = time() end
            rr.t = time(); rr.t0 = rr.t0 or time(); rr.kt = rr.kt or {}
        end
    else
        if V and V:IsShown() then Paint() end
    end
end)

-- OpenMap 던전 지도 끄기 (르엘 경로 지도만 쓰기) · 허브 > 지도 에서 다시 켤 수 있어요
--   OpenMap 의 설정 "Dungeon maps" (OpenMapDB.worldmap.dungeonMaps) 를 그대로 바꿔요
function ns.ApplyOpenMapDungeons()
    local om = _G.OpenMapDB and _G.OpenMapDB.worldmap
    if not om then return end
    local off = DB().omDungeonOff ~= false
    if off then om.dungeonMaps = false
    elseif DB().omDungeonTouched then om.dungeonMaps = true end
    DB().omDungeonTouched = true
    -- 지금 떠 있는 OpenMap 던전 지도도 닫아요
    if off and _G.OpenMapDungeonView and _G.OpenMapDungeonView:IsShown() then pcall(_G.OpenMapDungeonView.Hide, _G.OpenMapDungeonView) end
end
_G.LeelMap_ApplyOpenMapDungeons = ns.ApplyOpenMapDungeons

-- 허브 미리 보기 · 슬래시: /lmap 던전 (던전 밖에서도 아무 던전이나)
function ns.DungeonPreview(key, star)
    if not Data() then return end
    key = key or "deadmines"
    if not Dungeon(key) then return end
    previewKey = key
    if not WorldMapFrame:IsShown() then ToggleWorldMap() end
    if not V then Build() end
    cur.key, cur.floor = key, Dungeon(key).floors[1]
    cur.star, cur.starKey = star, star and key or nil
    -- 금빛 멈춤이 있는 층으로
    local st = star and D.routes[key] and D.routes[key].stops[star]
    if st and InList(Dungeon(key).floors, st[2]) then cur.floor = st[2] end
    hiddenByUser = false
    openMapID = WorldMapFrame:GetMapID()
    V:Show(); Fit(); Paint()
end
_G.LeelMap_DungeonPreview = ns.DungeonPreview
-- 지금 있는 던전 열쇠 (르엘 UI 선입 보드가 불러요)
_G.LeelMap_CurrentDungeonKey = function() local ok, k = pcall(CurrentKeyRaw); return ok and k or nil end

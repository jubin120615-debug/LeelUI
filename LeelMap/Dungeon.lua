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
        r = { key = key, t = time(), done = {} }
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
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pools.btn[used.btn] = b
    end
    b:SetSize(size, size)
    b:SetFrameLevel(V.pinLayer:GetFrameLevel() + 2)
    b.glow:Hide(); b.icon:Hide(); b.icon:SetRotation(0); b.fs:SetText("")
    b.drop:Hide(); b.dropEdge:Hide(); b.dropN:SetText(""); b.drops = nil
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
local function DrawPath(pts, style)
    local n = #pts
    if n < 4 then return end
    local main = style == "now"
    if style == "now" then
        -- C안 내비게이션 빛 선: 하늘색 빛 + 가는 흰 선 (화살표 없이 · 방향은 "다음" 꼬리표로)
        for j = 1, n - 3, 2 do Line(pts[j], pts[j + 1], pts[j + 2], pts[j + 3], 16, 0.5, 0.85, 1, 0.55, 1, true) end
        for j = 1, n - 3, 2 do Line(pts[j], pts[j + 1], pts[j + 2], pts[j + 3], 2.6, 1, 1, 1, 1, 3) end
        return
    elseif style == "later" then   -- 앞으로 갈 길: 하늘색 가는 선 (빛 없음)
        for j = 1, n - 3, 2 do Line(pts[j], pts[j + 1], pts[j + 2], pts[j + 3], 1.8, 0.56, 0.85, 1, 0.8, 0) end
    elseif style == "walked" then  -- 지나온 길: 흐린 회색
        for j = 1, n - 3, 2 do Line(pts[j], pts[j + 1], pts[j + 2], pts[j + 3], 1.4, 0.6, 0.6, 0.6, 0.45, -1) end
    else   -- 곁길: 연한 하늘색 점선 (3픽셀 선 · 5픽셀 빔)
        local on, carry = true, 0
        for j = 1, n - 3, 2 do
            local x1, y1, x2, y2 = pts[j] * MAP_W, pts[j + 1] * MAP_H, pts[j + 2] * MAP_W, pts[j + 3] * MAP_H
            local dx, dy = x2 - x1, y2 - y1
            local len = math.sqrt(dx * dx + dy * dy)
            local pos = 0
            while len > 0 and pos < len do
                local seg = math.max(0.5, (on and 3 or 5) - carry)
                local fits = pos + seg <= len
                local e = fits and (pos + seg) or len
                if on then Line((x1 + dx * pos / len) / MAP_W, (y1 + dy * pos / len) / MAP_H, (x1 + dx * e / len) / MAP_W, (y1 + dy * e / len) / MAP_H, 1.3, 0.81, 0.93, 1, 0.5, -1) end
                if fits then carry = 0; on = not on else carry = carry + (len - pos) end
                pos = e
                if not fits then break end
            end
        end
    end
    if not main then return end
    -- 화살표: 길을 따라 70픽셀마다
    local acc, STEP = 35, 70
    for j = 1, n - 3, 2 do
        local x1, y1, x2, y2 = pts[j] * MAP_W, pts[j + 1] * MAP_H, pts[j + 2] * MAP_W, pts[j + 3] * MAP_H
        local dx, dy = x2 - x1, y2 - y1
        local len = math.sqrt(dx * dx + dy * dy)
        local pos = 0
        while len > 0 and acc + (len - pos) >= STEP do
            pos = pos + (STEP - acc); acc = 0
            local f = pos / len
            local a = Tex("OVERLAY", 3, true)
            a:SetTexture(MEDIA .. "exit_glyph")
            a:SetSize(17, 17)
            a:SetPoint("CENTER", cv, "TOPLEFT", x1 + dx * f, -(y1 + dy * f))
            a:SetRotation(-math.atan2(dy, dx))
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

local Paint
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
                if s and StopDone(run, s) then st = "walked"
                elseif not s then st = firstOpenBoss and "later" or "walked"
                elseif firstOpenBoss and lg.stop <= firstOpenBoss then st = "now"
                else st = "later" end
                todo[#todo + 1] = { lg, st }
            end
        end
        table.sort(todo, function(a, b) return order[a[2]] < order[b[2]] end)   -- 지금 갈 길이 맨 위에
        for _, t in ipairs(todo) do DrawPath(t[1].pts, t[2]) end
    end
    local bosses = route and Bosses(route) or {}
    local nextIdx
    for i, s in ipairs(bosses) do if not StopDone(run, s) then nextIdx = i; break end end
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
                local b = Pin(isBoss and 30 or 18)
                b.stop, b.num, b.done = s, isBoss and bi or nil, done
                Place(b, s[3], s[4])
                b.ring:SetVertexColor(INK[1], INK[2], INK[3], 1)
                if isBoss then
                    if done then b.bg:SetVertexColor(0.42, 0.37, 0.36, 1) else b.bg:SetVertexColor(ACC[1], ACC[2], ACC[3], 1) end
                    if done then
                        b.icon:SetTexture("Interface\\RAIDFRAME\\ReadyCheck-Ready"); b.icon:SetVertexColor(1, 1, 1, 1); b.icon:SetSize(18, 18); b.icon:SetRotation(0); b.icon:Show()
                    else
                        b.fs:SetFont(NUM, 19, ""); b.fs:SetText(tostring(bi)); b.fs:SetTextColor(0.23, 0.11, 0.14, 1)
                    end
                    if bi == nextIdx then
                        b.ring:SetVertexColor(1, 1, 1, 1)
                        b.glow:SetVertexColor(ACC[1], ACC[2], ACC[3], 0.55); b.glow:Show()
                    end
                else
                    b.bg:SetVertexColor(done and 0.42 or 0.78, done and 0.37 or 0.72, done and 0.36 or 0.95, 1)
                    b.fs:SetText("")
                end
                -- 르엘 BiS: 이 멈춤에서 나오는 내게 좋은 템
                local dl = drops and drops[si]
                if dl and #dl > 0 then
                    b.drops = dl
                    b.drop:SetTexture(dl[1].icon or 134400); b.drop:Show()
                    if dl[1].bis then b.dropEdge:SetColorTexture(1, 0.82, 0.35, 1) else b.dropEdge:SetColorTexture(0.5, 0.86, 0.6, 1) end
                    b.dropEdge:Show()
                    if #dl > 1 then b.dropN:SetText("+" .. (#dl - 1)); b.dropN:SetTextColor(1, 1, 1) end
                end
                -- 르엘 BiS 에서 "던전 경로 보기": 그 템이 나오는 멈춤을 금빛으로
                if cur.star == si and cur.starKey == cur.key then
                    b.ring:SetVertexColor(1, 0.82, 0.35, 1)
                    b.glow:SetVertexColor(1, 0.82, 0.35, 0.75); b.glow:Show()
                    if not isBoss or done then b.bg:SetVertexColor(1, 0.82, 0.35, 1) end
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
                b.ring:SetVertexColor(INK[1], INK[2], INK[3], 1)
                b.bg:SetVertexColor(1, 0.82, 0.35, 1)
                b.fs:SetFont(FontOf(), 13, ""); b.fs:SetText("!"); b.fs:SetTextColor(0.23, 0.16, 0.06, 1)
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
                b.ring:SetVertexColor(INK[1], INK[2], INK[3], 1)
                b.bg:SetVertexColor(0.62, 0.89, 0.75, 1)
                local up = l[5] == "^"
                b.icon:SetTexture(MEDIA .. "exit_glyph"); b.icon:SetSize(15, 15); b.icon:SetVertexColor(1, 1, 1, 1)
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
    -- 여기 (게임이 알려주는 방)
    local here = RoomHere(cur.key)
    V.here:Hide()
    if here and here.floor == cur.floor then
        local hr = V.here
        hr:ClearAllPoints(); Place(hr, here.u, here.v)
        hr.name = here.name
        hr.tag.fs:SetText(T("여기쯤") .. " · " .. tostring(here.name))
        hr.tag:SetWidth(hr.tag.fs:GetStringWidth() + 20)
        hr.tag:ClearAllPoints()
        if here.u > 0.72 then hr.tag:SetPoint("RIGHT", hr, "LEFT", -6, 0) else hr.tag:SetPoint("LEFT", hr, "RIGHT", 6, 0) end
        hr:Show()
    end
    -- C안: 다음 우두머리 옆에 분홍 꼬리표 · 입구에 "출발" · 왼쪽 위 작은 진행 칩
    V.tag:Hide(); V.start:Hide()
    local s = nextIdx and bosses[nextIdx]
    if s and s[2] == cur.floor then
        V.tag.fs:SetText(T("다음") .. " · " .. Pick(s[5], s[6]))
        V.tag:SetWidth(V.tag.fs:GetStringWidth() + 26)
        V.tag:ClearAllPoints()
        if s[3] > 0.72 then V.tag:SetPoint("RIGHT", cv, "TOPLEFT", s[3] * MAP_W - 24, -s[4] * MAP_H)
        else V.tag:SetPoint("LEFT", cv, "TOPLEFT", s[3] * MAP_W + 24, -s[4] * MAP_H) end
        V.tag.stop, V.tag.num = s, nextIdx
        V.tag:Show()
    end
    local m1 = route and route.main[1]
    if m1 and m1[1] == cur.floor and #m1[4] >= 2 and not (nextIdx and nextIdx > 1) then
        V.start:ClearAllPoints(); V.start:SetPoint("TOP", cv, "TOPLEFT", m1[4][1] * MAP_W, -m1[4][2] * MAP_H - 14)
        V.start:Show()
    end
    local chip = V.pill
    if s and s[2] ~= cur.floor then
        local fl = D.floors[s[2]]
        chip.fs:SetText((nextIdx - 1) .. "/" .. #bosses .. "   |cffa99692" .. T("다음") .. "|r " .. Pick(s[5], s[6])
            .. (fl and ("  |cff9fe3c0(" .. Pick(fl.ko, fl.en) .. ")|r") or ""))
    elseif s then chip.fs:SetText((nextIdx - 1) .. "/" .. #bosses)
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
    tag:SetHeight(28); tag:SetFrameLevel(V.pinLayer:GetFrameLevel() + 8)
    tag.bg = tag:CreateTexture(nil, "BACKGROUND"); tag.bg:SetAllPoints(); tag.bg:SetTexture(MEDIA .. "pill22")
    tag.bg:SetVertexColor(ACC[1], ACC[2], ACC[3], 1)
    tag.sh = tag:CreateTexture(nil, "BACKGROUND", nil, -1); tag.sh:SetTexture(MEDIA .. "pill22")
    tag.sh:SetPoint("TOPLEFT", -2, 2); tag.sh:SetPoint("BOTTOMRIGHT", 2, -3); tag.sh:SetVertexColor(INK[1], INK[2], INK[3], 0.8)
    tag.fs = tag:CreateFontString(nil, "OVERLAY"); tag.fs:SetFont(FontOf(), 15, ""); tag.fs:SetPoint("CENTER", 0, 0)
    tag.fs:SetTextColor(0.23, 0.11, 0.14)
    tag:SetScript("OnEnter", function(self) TipStop(self) end)
    tag:RegisterForClicks("RightButtonUp")
    tag:SetScript("OnClick", function(self) if self.stop then ToggleDone(self.stop) end end)
    tag:SetScript("OnLeave", function() GameTooltip:Hide() end)
    V.tag = tag
    -- 입구 "출발"
    local start = CreateFrame("Frame", nil, V.pinLayer)
    start:SetSize(48, 22); start:SetFrameLevel(V.pinLayer:GetFrameLevel() + 7)
    start.bg = start:CreateTexture(nil, "BACKGROUND"); start.bg:SetAllPoints(); start.bg:SetTexture(MEDIA .. "pill22")
    start.bg:SetVertexColor(INK[1], INK[2], INK[3], 0.9)
    start.fs = start:CreateFontString(nil, "OVERLAY"); start.fs:SetFont(FontOf(), 13, ""); start.fs:SetPoint("CENTER")
    start.fs:SetTextColor(1, 1, 1); start.fs:SetText(T("출발"))
    start:SetWidth(start.fs:GetStringWidth() + 20)
    V.start = start
    -- 여기쯤: 게임이 던전 안 좌표를 안 줘서 방 이름으로 짚어요 · 퍼지는 고리 + 꼬리표
    local hr = CreateFrame("Frame", nil, V.pinLayer)
    hr:SetSize(22, 22); hr:SetFrameLevel(V.pinLayer:GetFrameLevel() + 30)
    hr.wave = hr:CreateTexture(nil, "BACKGROUND"); hr.wave:SetTexture(MEDIA .. "circle"); hr.wave:SetPoint("CENTER")
    hr.wave:SetVertexColor(1, 0.84, 0.36, 0.6)
    hr.wave2 = hr:CreateTexture(nil, "BACKGROUND"); hr.wave2:SetTexture(MEDIA .. "circle"); hr.wave2:SetPoint("CENTER")
    hr.wave2:SetVertexColor(1, 0.84, 0.36, 0.6)
    hr.ring = hr:CreateTexture(nil, "ARTWORK"); hr.ring:SetTexture(MEDIA .. "circle"); hr.ring:SetSize(22, 22); hr.ring:SetPoint("CENTER")
    hr.ring:SetVertexColor(INK[1], INK[2], INK[3], 1)
    hr.dot = hr:CreateTexture(nil, "OVERLAY"); hr.dot:SetTexture(MEDIA .. "circle"); hr.dot:SetSize(16, 16); hr.dot:SetPoint("CENTER")
    hr.dot:SetVertexColor(1, 0.84, 0.36, 1)
    hr.tag = CreateFrame("Frame", nil, hr); hr.tag:SetHeight(22)
    hr.tag.bg = hr.tag:CreateTexture(nil, "BACKGROUND"); hr.tag.bg:SetAllPoints(); hr.tag.bg:SetTexture(MEDIA .. "pill22")
    hr.tag.bg:SetVertexColor(1, 0.84, 0.36, 1)
    hr.tag.fs = hr.tag:CreateFontString(nil, "OVERLAY"); hr.tag.fs:SetFont(FontOf(), 13, ""); hr.tag.fs:SetPoint("CENTER")
    hr.tag.fs:SetTextColor(INK[1], INK[2], INK[3])
    hr:EnableMouse(true)
    hr:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(T("여기 (대략)"), 1, 0.84, 0.36)
        GameTooltip:AddLine(self.name or "", 1, 1, 1)
        GameTooltip:AddLine(T("게임이 던전 안 내 자리를 안 알려줘서 지금 있는 구역으로 짚어요"), 0.55, 0.55, 0.55, true); GameTooltip:Show()
    end)
    hr:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hr:SetScript("OnUpdate", function(self)
        local t = GetTime()
        for k, w in ipairs({ self.wave, self.wave2 }) do
            local p = ((t + (k - 1) * 0.8) % 1.6) / 1.6
            w:SetSize(22 + 40 * p, 22 + 40 * p); w:SetAlpha((1 - p) * 0.7)
        end
    end)
    hr:Hide()
    V.here = hr
    -- 아래 가운데 범례 한 줄
    local lg = CreateFrame("Frame", nil, V)
    lg:SetHeight(24); lg:SetPoint("BOTTOM", V, "BOTTOM", 0, 10); lg:SetFrameLevel(V:GetFrameLevel() + 20)
    lg.bg = lg:CreateTexture(nil, "BACKGROUND"); lg.bg:SetAllPoints(); lg.bg:SetTexture(MEDIA .. "pill22")
    lg.bg:SetVertexColor(0.1, 0.075, 0.07, 0.85)
    local x = 12
    local items = {
        { ACC, "우두머리" }, { { 0.78, 0.72, 0.95 }, "선택 · 희귀" }, { { 1, 0.82, 0.35 }, "메모" },
        { { 0.62, 0.89, 0.75 }, "계단" }, { { 1, 0.84, 0.36 }, "여기" },
    }
    for _, it in ipairs(items) do
        local d = lg:CreateTexture(nil, "ARTWORK"); d:SetTexture(MEDIA .. "circle"); d:SetSize(10, 10)
        d:SetVertexColor(it[1][1], it[1][2], it[1][3], 1); d:SetPoint("LEFT", lg, "LEFT", x, 0)
        local f = MakeFS(lg, 11.5, { 0.85, 0.78, 0.76 }); f:SetPoint("LEFT", d, "RIGHT", 4, 0); f:SetText(T(it[2]))
        x = x + 14 + f:GetStringWidth() + 12
    end
    local ln = lg:CreateTexture(nil, "ARTWORK"); ln:SetColorTexture(ACC[1], ACC[2], ACC[3], 1); ln:SetSize(16, 4); ln:SetPoint("LEFT", lg, "LEFT", x, 0)
    local lf = MakeFS(lg, 11.5, ACC); lf:SetPoint("LEFT", ln, "RIGHT", 5, 0); lf:SetText(T("지금 갈 길"))
    x = x + 21 + lf:GetStringWidth() + 12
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

SLASH_LEELDPOS1 = "/르엘던전위치"
SlashCmdList.LEELDPOS = function(msg)
    if not LOC then return end
    msg = (msg or ""):lower()
    if msg == "끄기" or msg == "off" then LeelMapDB = LeelMapDB or {}; LeelMapDB.dpos = false; print("|cfff2b3c2[르엘 지도]|r " .. T("던전 내 위치: 꺼짐"))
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
        if V and V:IsShown() then Paint() end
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
            if r and (r.key ~= key or r.stale or (time() - (r.t or 0)) > 3 * 3600) then DB().drun = nil end
            Run(key).t = time()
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

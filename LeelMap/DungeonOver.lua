-- LeelMap / DungeonOver.lua
-- 던전 전체 지도 오버레이: 게임 미니맵 그림을 이어 붙인 지도를 상자 없이 화면 위에
--   · 평소 = 미니맵 왼쪽에 작게 (지금 층만) · 단축키 = 가운데 크게 (다른 층은 회색) · 싸움이 시작되면 작게
--   · 북쪽이 위 (게임 미니맵과 같은 방향 · 설정에서 바꿔요) · 지금 갈 길 = 밝은 민트 · 지나온 길 = 회색 · 계단에 다음 층 이름
--   · 층: 방 이름 → 본 몹 → 걸은 시간 (방 이름 없는 층) · 단축키로 직접 넘기기 · 마우스는 통과
--   · 내 자리 = 「여기쯤」: 게임이 던전 안 좌표를 안 줘서, 지금 갈 길을 얼마나 걸었는지로 짐작해요
--     (우두머리를 잡거나 · 방 이름이 바뀌거나 · 아는 몹이 보이면 그 자리로 다시 맞춰요)
local ADDON, ns = ...
local D, DX = ns.DungeonData, ns.DX
if not (D and DX) then return end
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\media\\"
local NUM = MEDIA .. "BarlowCondensed-ExtraBoldItalic.ttf"
local MAP_W, MAP_H, TILE = 1002, 668, 256
local ACC, YEL, MINT = { 1, 0.69, 0.77 }, { 1, 0.84, 0.35 }, { 0.47, 1, 0.78 }
local HEAD = "|cfff2b3c2[르엘 지도]|r "
local atan2, rad = math.atan2 or math.atan, math.rad

local function T(s) local L = _G.LeelUI; if L and L.L then return L.L(s) end return s end
local function IsKo() return (GetLocale and GetLocale() == "koKR") or (_G.LeelUI and _G.LeelUI.lang == "ko") end
local function Pick(ko, en) if IsKo() or not en or en == "" then return ko end return en end
local function FontOf() local L = _G.LeelUI; return (L and L.FONT) or STANDARD_TEXT_FONT end
local function DB() LeelMapDB = LeelMapDB or {}; return LeelMapDB end
local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Say(s) print(HEAD .. s) end

local byKey = {}
for _, d in ipairs(D.dungeons) do byKey[d.key] = d end

----------------------------------------------------------------------
-- 층 좌표: 지도 (0~1) ↔ 세계
----------------------------------------------------------------------
local function ToWorld(floor, u, v)
    local w = D.world and D.world[floor]
    if not w then return end
    if w.f then
        local f = w.f
        local det = f[1] * f[5] - f[2] * f[4]
        if det == 0 then return end
        local du, dv = u - f[3], v - f[6]
        return (du * f[5] - f[2] * dv) / det, (f[1] * dv - du * f[4]) / det
    end
    return w[3] - v * (w[3] - w[1]), w[4] - u * (w[4] - w[2])
end
local function ToFloor(floor, x, y)
    local w = D.world and D.world[floor]
    if not w then return end
    if w.f then local f = w.f; return f[1] * x + f[2] * y + f[3], f[4] * x + f[5] * y + f[6] end
    return (w[4] - y) / (w[4] - w[2]), (w[3] - x) / (w[3] - w[1])
end
-- 지도 그림에서 북쪽이 위에서 시계 방향으로 얼마나 돌아가 있나
local function NorthTurn(floor)
    local w = D.world and D.world[floor]
    if not (w and w.f) then return 0 end
    return atan2(w.f[1] * MAP_W, -w.f[4] * MAP_H)
end
-- 지도 1픽셀 = 몇 야드
local function YardsPerPx(floor)
    local x0, y0 = ToWorld(floor, 0, 0)
    local x1, y1 = ToWorld(floor, 1, 0)
    if not (x0 and x1) then return 0.7 end
    return math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) / MAP_W
end

----------------------------------------------------------------------
-- 길: 구간마다 어느 우두머리로 가는 길인지 · 지금 / 지나옴 / 나중
----------------------------------------------------------------------
-- 직팟 길: 큰길 · 곁길을 점으로 이어 붙인 그물에서, 고른 우두머리까지 가장 짧은 길
-- 지름길: 자료에 없는 이음길 (미니맵 그림을 보고 직접 이은 곳 · 앞뒤 끝은 이미 있는 길 위) · 가장 짧은 길을 찾을 때만 써요
local CUTS = {
    -- 줄파락: 첫 광장 왼쪽 아래 울타리 문 → 벨라타 · 가즈릴라 쪽
    zulfarrak = { { 219, { 0.5016, 0.4344, 0.4793, 0.4618, 0.4661, 0.4877, 0.4570, 0.5136 } } },
}
-- 한 지도에 높이가 둘 겹친 던전: 큰길의 [몇 번째 구간] = 위층 · 거기서 뛰어내리는 자리 (한쪽으로만)
--   겹쳐 지나가는 두 길을 이어 버리면 계단을 건너뛰고 질러가요 (서쪽: 텐드리스를 빼면 길이 아래로 그려지던 일 · 2026-12-30)
local UPPER = { diremaul_west = { [3] = { 0.262, 0.445 } } }
local webs, shortLegs = {}, {}
local function Web(key)
    if webs[key] then return webs[key] end
    local N, E = {}, {}
    local function Node(f, u, v)
        local x, y = ToWorld(f, u, v)
        if not x then x, y = -v * MAP_H * 0.7, -u * MAP_W * 0.7 end
        N[#N + 1] = { f, u, v, x, y }; E[#N] = {}
        return #N
    end
    local function Dist(a, b) return math.sqrt((N[a][4] - N[b][4]) ^ 2 + (N[a][5] - N[b][5]) ^ 2) end
    local function Join(a, b, d) d = d or Dist(a, b); E[a][#E[a] + 1] = { b, d }; E[b][#E[b] + 1] = { a, d } end
    local function Lay(f, pts, prev, jump)
        local up = jump and true or nil
        for j = 1, #pts - 1, 2 do
            local n = 1
            if j > 1 then
                local x0, y0 = ToWorld(f, pts[j - 2], pts[j - 1]); local x1, y1 = ToWorld(f, pts[j], pts[j + 1])
                if x0 and x1 then n = math.max(1, math.ceil(math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) / 4)) end
            end
            for q = 1, n do
                local u, v = pts[j], pts[j + 1]
                if j > 1 then u = pts[j - 2] + (pts[j] - pts[j - 2]) * q / n; v = pts[j - 1] + (pts[j + 1] - pts[j - 1]) * q / n end
                local id = Node(f, u, v)
                N[id].up = up
                if prev and N[prev].up and not up and N[prev][1] == f then E[prev][#E[prev] + 1] = { id, Dist(prev, id) }      -- 뛰어내리기: 다시 못 올라가요
                elseif prev then Join(prev, id, N[prev][1] ~= f and 5 or nil) end
                prev = id
            end
            if up and math.abs(pts[j] - jump[1]) < 0.003 and math.abs(pts[j + 1] - jump[2]) < 0.003 then up = nil end
        end
        return prev
    end
    local r, prev = ns.RouteOf(key), nil
    for k, p in ipairs(r.main) do prev = Lay(p[1], p[4], prev, UPPER[key] and UPPER[key][k]) end
    local head0 = {}
    for _, p in ipairs(r.side or {}) do head0[#N + 1] = true; Lay(p[1], p[3], nil) end
    -- 같은 층에서 6.5야드 안에 있는 점끼리 잇기 (같은 통로를 다시 지나는 곳 · 더 넓히면 벽 너머로 질러가요)
    local cell = {}
    for i, n in ipairs(N) do
        local cx, cy = math.floor(n[4] / 6.5), math.floor(n[5] / 6.5)
        for ax = cx - 1, cx + 1 do for ay = cy - 1, cy + 1 do
            for _, o in ipairs(cell[n[1] .. ":" .. ax .. ":" .. ay] or {}) do if o < i - 1 and N[o].up == N[i].up and Dist(i, o) < 6.5 then Join(i, o) end end
        end end
        local k = n[1] .. ":" .. cx .. ":" .. cy
        cell[k] = cell[k] or {}; table.insert(cell[k], i)
    end
    -- 지름길의 두 끝을 같은 층에서 가장 가까운 길 위 자리에 이어요
    for _, cut in ipairs(CUTS[key] or {}) do
        local n0 = #N
        Lay(cut[1], cut[2], nil)
        local n1 = #N
        local function Hook(id, other)
            local b, bd
            for i = 1, n0 do if N[i][1] == cut[1] and i ~= other then local d = Dist(id, i); if (not bd or d < bd) and (not other or Dist(i, other) > 60) then b, bd = i, d end end end
            if b and bd < 60 then Join(id, b) end
            return b
        end
        Hook(n1, Hook(n0 + 1))
    end
    -- 큰길과 떨어져 있는 곁길: 25야드 안의 가장 가까운 자리에 이어요 (같은 층) · 없으면 시작점 바로 위아래 층의 계단
    for _ = 1, 12 do
        local got, st = { [1] = true }, { 1 }
        while #st > 0 do
            local u = table.remove(st)
            for _, e in ipairs(E[u]) do if not got[e[1]] then got[e[1]] = true; st[#st + 1] = e[1] end end
        end
        local lone, away = {}, false
        for i in ipairs(N) do if not got[i] then lone[#lone + 1] = i; away = true end end
        if not away then break end
        local bi, bj, bd = nil, nil, 25
        for _, i in ipairs(lone) do for j in ipairs(N) do if got[j] and N[j][1] == N[i][1] then
            local d = Dist(i, j); if d < bd then bi, bj, bd = i, j, d end
        end end end
        if not bi then
            for _, i in ipairs(lone) do if head0[i] then for j in ipairs(N) do if got[j] and N[j][1] ~= N[i][1] then
                local d = Dist(i, j); if d < bd then bi, bj, bd = i, j, d end
            end end end end
        end
        if not bi then break end
        Join(bi, bj, math.max(5, bd))
    end
    webs[key] = { N, E }
    return webs[key]
end
local function Shortest(web, a, b)
    local E = web[2]
    local dist, from, heap = { [a] = 0 }, {}, { { 0, a } }
    while #heap > 0 do
        local top = heap[1]
        local z = table.remove(heap)
        if #heap > 0 then
            local i = 1
            while true do
                local c = i * 2
                if c > #heap then break end
                if c < #heap and heap[c + 1][1] < heap[c][1] then c = c + 1 end
                if heap[c][1] >= z[1] then break end
                heap[i] = heap[c]; i = c
            end
            heap[i] = z
        end
        local d, u = top[1], top[2]
        if u == b then break end
        if d <= dist[u] then
            for _, e in ipairs(E[u]) do
                local nd = d + e[2]
                if not dist[e[1]] or nd < dist[e[1]] - 1e-9 then
                    dist[e[1]] = nd; from[e[1]] = u
                    local i = #heap + 1
                    while i > 1 do
                        local h = math.floor(i / 2)
                        if heap[h][1] <= nd then break end
                        heap[i] = heap[h]; i = h
                    end
                    heap[i] = { nd, e[1] }
                end
            end
        end
    end
    if not dist[b] then return end
    local l = { b }
    while l[#l] ~= a do l[#l + 1] = from[l[#l]] end
    local out = {}
    for i = #l, 1, -1 do out[#out + 1] = l[i] end
    return out
end
-- 큰길에서 20야드 넘게 떨어진 우두머리가 있나 (곁길 끝 방: 줄파락 안투술 · 스칼로맨스 방들) → 곁길까지 이어서 그려요
local offMain = {}
local function OffMain(key, route)
    if offMain[key] ~= nil then return offMain[key] end
    local r = false
    for _, st in ipairs(route.stops) do
        if st[1] == "boss" and route.side and #route.side > 0 then
            local k, x, y, best = YardsPerPx(st[2]), st[3] * MAP_W, st[4] * MAP_H, 1e9
            for _, p in ipairs(route.main) do if p[1] == st[2] then
                local q = p[4]
                for j = 1, #q - 3, 2 do
                    local ax, ay = q[j] * MAP_W, q[j + 1] * MAP_H
                    local ux, uy = q[j + 2] * MAP_W - ax, q[j + 3] * MAP_H - ay
                    local f = math.max(0, math.min(1, ((x - ax) * ux + (y - ay) * uy) / math.max(1e-6, ux * ux + uy * uy)))
                    best = math.min(best, math.sqrt((x - ax - ux * f) ^ 2 + (y - ay - uy * f) ^ 2))
                end
            end end
            if best < 1e9 and best * k > 20 then r = true; break end
        end
    end
    offMain[key] = r
    return r
end
local function LegsOf(key, route)
    if ns.TribOn and ns.TribOn(key) then return DX.Legs(key, route) end          -- 공물 런 = 정해 둔 길
    local stops, any = {}, OffMain(key, route)
    for i, st in ipairs(route.stops) do if st[1] == "boss" then if DX.Skipped and DX.Skipped(key, st, true) then any = true else stops[#stops + 1] = i end end end
    if not any then return DX.Legs(key, route) end
    local ck = key .. ":" .. table.concat(stops, ",")
    if shortLegs[ck] then return shortLegs[ck] end
    local web = Web(key)
    local N = web[1]
    local legs, at = {}, 1
    for _, si in ipairs(stops) do
        local st = route.stops[si]
        local bx, by = ToWorld(st[2], st[3], st[4])
        local to, bd
        for i, n in ipairs(N) do
            if n[1] == st[2] and (n.up or false) == (UPPER[key] and st[6] == "Illyanna Ravenoak" or false) then
                local d = bx and ((n[4] - bx) ^ 2 + (n[5] - by) ^ 2) or ((n[2] - st[3]) ^ 2 + (n[3] - st[4]) ^ 2)
                if not bd or d < bd - 0.01 then to, bd = i, d end
            end
        end
        local way = to and Shortest(web, at, to)
        if not way then return DX.Legs(key, route) end          -- 이을 수 없으면 원래 길
        local cur
        for _, id in ipairs(way) do
            local n = N[id]
            if not cur or cur.floor ~= n[1] then cur = { floor = n[1], pts = {}, stop = si }; legs[#legs + 1] = cur end
            cur.pts[#cur.pts + 1] = n[2]; cur.pts[#cur.pts + 1] = n[3]
        end
        at = to
    end
    shortLegs[ck] = legs
    return legs
end
ns.OverLegs = LegsOf
ns.wayHooks[#ns.wayHooks + 1] = function(key)
    webs[key], offMain[key] = nil, nil
    for k in pairs(shortLegs) do if k:sub(1, #key + 1) == key .. ":" then shortLegs[k] = nil end end
end
local fake                 -- 미리 보기 (던전 밖) 기록: 진짜 기록은 안 건드려요
local function RunOf(key)
    if fake then return fake end
    return DX.Run(key)
end
local function Plan(key)
    local route = ns.RouteOf(key)
    if not route then return end
    local run = RunOf(key)
    local bosses = DX.Bosses(route)
    local ni = DX.NextBoss(run, bosses)
    local tgt = ni and bosses[ni]
    local tgtAt
    local bossAt = {}            -- 멈춤 번호 → 그다음 우두머리
    do
        local nb
        for i = #route.stops, 1, -1 do
            if route.stops[i][1] == "boss" then nb = route.stops[i] end
            if route.stops[i] == tgt then tgtAt = i end
            bossAt[i] = nb
        end
    end
    local legs = LegsOf(key, route)
    local out, any = {}, false
    for i, lg in ipairs(legs) do
        local b = bossAt[lg.stop]
        local st = "later"
        if b and b == tgt then st = "now"; any = true
        elseif not tgt or (b and DX.StopDone(run, b)) then st = "walked" end
        out[i] = { floor = lg.floor, pts = lg.pts, st = st, stop = lg.stop }
    end
    -- 그 우두머리로 가는 구간이 따로 없으면 그다음 구간까지가 지금 갈 길
    if tgtAt and not any then
        for _, o in ipairs(out) do if o.stop >= tgtAt then
            local s = o.stop
            for _, q in ipairs(out) do if q.stop == s then q.st = "now" end end
            break
        end end
    end
    local done = 0
    local want = 0
    for _, b in ipairs(bosses) do
        if not DX.Skipped(key, b) then want = want + 1; if DX.StopDone(run, b) then done = done + 1 end end
    end
    return { route = route, run = run, bosses = bosses, legs = out, tgt = tgt, ni = ni, done = done, want = want, key = key, pick = DX.PickN() }
end

----------------------------------------------------------------------
-- 지금 층 · 내 자리 (여기쯤)
----------------------------------------------------------------------
local S = { key = nil, floor = nil }
local function FloorNo(key, floor)
    for i, f in ipairs(byKey[key].floors) do if f == floor then return i end end
    return 1
end
-- 지금 갈 길을 점으로 늘어놓기: { 층, 지도 x, y, 여기까지 야드 }
--   door = 문으로 다시 들어온 판 (죽고 돌아온 때): 이미 지나온 길까지 입구부터 이어요
local function Track(plan, door)
    -- door = "all": 순서와 다르게 도는 판 · 입구부터 끝까지 길 전체 (지도 어디를 눌러도 거기로)
    local out, yd = {}, 0
    local lastNow = 0
    for i, lg in ipairs(plan.legs) do lg.ends = nil; if lg.st == "now" then lastNow = i end end
    for i, lg in ipairs(plan.legs) do
        if lg.st == "now" or door == "all" or (door and i < lastNow) or not plan.tgt then      -- 다 잡았으면: 지나온 길 전체 위에서 자리를 짚어요
            local k = YardsPerPx(lg.floor)
            for j = 1, #lg.pts - 1, 2 do
                local x, y = lg.pts[j] * MAP_W, lg.pts[j + 1] * MAP_H
                local last = out[#out]
                if last and last[1] == lg.floor and j > 1 then yd = yd + k * math.sqrt((x - last[2]) ^ 2 + (y - last[3]) ^ 2) end
                out[#out + 1] = { lg.floor, x, y, yd }
            end
            if plan.tgt and lg.st ~= "later" then lg.ends = yd end
            if lg.st == "now" then plan.goal = yd end
        end
    end
    return out, yd
end
-- 다음 우두머리까지 남은 길 (길 전체를 쓰는 판이면 그 우두머리 자리까지 · 지나쳤으면 되돌아갈 만큼)
local function Left() return math.abs(((S.door == "all" and S.plan and S.plan.goal) or S.total) - S.at) end
-- 걸은 거리 → 그 자리 (층, x, y, 가는 방향)
local function SpotAt(track, at)
    local n = #track
    if n == 0 then return end
    for i = 1, n - 1 do
        local a, b = track[i], track[i + 1]
        if b[4] >= at and b[4] > a[4] and a[1] == b[1] then
            local f = math.max(0, (at - a[4]) / (b[4] - a[4]))
            return a[1], a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f, b[2] - a[2], b[3] - a[3]
        end
    end
    local e = track[n]
    return e[1], e[2], e[3], 0, 0
end
-- 그 자리에서 가장 가까운 길 위 거리 (reach 야드 안일 때만)
local function Nearest(track, floor, x, y, reach)
    local best, bd
    for _, p in ipairs(track) do
        if p[1] == floor then
            local d = (p[2] - x) ^ 2 + (p[3] - y) ^ 2
            if not bd or d < bd then best, bd = p, d end
        end
    end
    if best and math.sqrt(bd) * YardsPerPx(floor) <= reach then return best[4] end
end
local function Num(f, ...)
    if type(f) ~= "function" then return end
    local ok, v = pcall(f, ...)
    if ok and type(v) == "number" and not Secret(v) then return v end
end
----------------------------------------------------------------------
-- 가는 쪽: 던전 안에선 게임이 보는 방향을 안 줘요 → 먼 비행 조련사 하나를 길 안내로 잡아 두고
--   화면 가장자리에 걸린 그 표시의 자리로 화면이 어느 쪽을 보는지 거꾸로 알아내요 (밖에서 재어 만든 표 · 대개 10도 안쪽)
--   길 안내 표시는 감춰 두고, 던전을 나가면 원래 길 안내로 돌려놔요
----------------------------------------------------------------------
local TURN = { { 0, 0 }, { 17.6, 12.5 }, { 42.7, 30.8 }, { 53.3, 35.5 }, { 70.8, 43.7 }, { 89.5, 66.7 }, { 97.6, 77.8 }, { 116.8, 111 }, { 127.8, 128 }, { 136.8, 147.5 }, { 149.8, 157 }, { 160.7, 168.8 }, { 180, 180 } }
local PIN = (Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode) or 2
local head = { t = 0, fail = 0 }
local busy = function() return false end          -- 위치 시험 · 자리 찾기가 길 안내를 쓰는 중인지 (아래에서 채워요)
local function HeadStop()
    local kept = DB().navKept
    if head.id or kept then
        DB().navKept = nil
        head.id, head.yaw = nil, nil
        if kept and ns.DungeonLocator and ns.DungeonLocator.Restore then pcall(ns.DungeonLocator.Restore, kept) end
        if SuperTrackedFrame and head.hid then SuperTrackedFrame:Show() end
        head.hid = nil
    end
end
local function Tracked()
    local ok, k, id = pcall(C_SuperTrack.GetSuperTrackedMapPin)
    if ok and not Secret(k) and not Secret(id) and k == PIN then return id end
end
local function HeadTick(el)
    local L = ns.DungeonLocator
    if DB().doverHead == false or DB().doverMe == false or fake or not (IsInInstance and IsInInstance()) or head.fail > 8
        or not (C_SuperTrack and C_SuperTrack.SetSuperTrackedMapPin and C_Navigation and C_Navigation.GetFrame and L and L.Note) then HeadStop() return end
    if busy() then head.yaw = nil return end
    local fl, x, y = SpotAt(S.track, S.at)
    local wx, wy = ToWorld(fl or S.floor, (x or MAP_W / 2) / MAP_W, (y or MAP_H / 2) / MAP_H)
    if not wx then return end
    if not head.id or head.key ~= S.key then
        -- 멀고 높이 차가 작은 곳 (자리가 조금 틀려도 방향은 거의 그대로)
        local side = UnitFactionGroup and UnitFactionGroup("player") == "Alliance" and 1 or 2
        local best, bv
        for id, nd in pairs(D.taxi) do
            if (nd[2] == 3 or nd[2] == side) and not (head.bad and head.bad[id]) then
                local h = math.sqrt((nd[3] - wx) ^ 2 + (nd[4] - wy) ^ 2)
                local v = math.abs(nd[5] + 18) / h + h / 1e5
                if h > 1500 and (not bv or v < bv) then best, bv = id, v end
            end
        end
        if not best then return end
        if not DB().navKept then DB().navKept = L.Note() or {} end
        head.id, head.key, head.t = best, S.key, 99
    end
    head.t = head.t + el
    if Tracked() ~= head.id then
        head.yaw = nil
        -- 다른 것이 길 안내를 바꿨어요: 3초에 한 번만 다시 잡고, 자꾸 바뀌면 그만둬요
        if head.t >= 3 and not InCombatLockdown() then
            if head.set then head.fail = head.fail + 1 end
            head.t, head.set = 0, true
            pcall(C_SuperTrack.SetSuperTrackedMapPin, PIN, head.id)
        end
        return
    end
    if SuperTrackedFrame and SuperTrackedFrame:IsShown() then SuperTrackedFrame:Hide(); head.hid = true end
    local okF, f = pcall(C_Navigation.GetFrame)
    if not okF or not f or Secret(f) then head.yaw = nil return end
    local ok, sx, sy = pcall(f.GetCenter, f)
    if not ok or type(sx) ~= "number" or Secret(sx) then head.yaw = nil return end
    local W, H = UIParent:GetSize()
    local X, Y = sx - W / 2, (sy - H / 2) * (W / H) / (16 / 9)
    if X * X + Y * Y < 100 then return end
    local a = math.deg(atan2(Y, X)) - 90
    a = (a + 180) % 360 - 180
    local m, r = math.abs(a), 180
    for i = 2, #TURN do
        if m <= TURN[i][1] then
            local p, q = TURN[i - 1], TURN[i]
            r = p[2] + (q[2] - p[2]) * (m - p[1]) / (q[1] - p[1]); break
        end
    end
    local nd = D.taxi[head.id]
    head.yaw = atan2(nd[4] - wy, nd[3] - wx) - math.rad(a < 0 and -r or r)
    head.fail, head.set = 0, nil
end
-- 보는 쪽 (북쪽 = 0 · 왼쪽으로 돌면 커져요): 게임이 주면 그것, 아니면 표시로 알아낸 것
local function Face()
    local f = Num(GetPlayerFacing)
    if f then return f end
    return head.yaw
end
-- 이동 키: 보는 쪽에서 얼마나 틀어서 걷나 (0 = 앞으로 · π = 뒷걸음 · π/2 = 왼쪽 옆걸음)
local function Held(cmd)
    if not (GetBindingKey and IsKeyDown) then return false end
    for _, k in ipairs({ GetBindingKey(cmd) }) do
        k = k:match("([^%-]+)$") or k          -- "SHIFT-S" → "S"
        local ok, d = pcall(IsKeyDown, k)
        if ok and d and not Secret(d) then return true end
    end
    return false
end
local function Side()
    local look = IsMouselooking and IsMouselooking()
    local both = IsMouseButtonDown and IsMouseButtonDown("LeftButton") and IsMouseButtonDown("RightButton")
    local fwd, back = Held("MOVEFORWARD") or both, Held("MOVEBACKWARD")
    -- 오른쪽 마우스를 누른 채 돌기 키 = 옆걸음
    local left = Held("STRAFELEFT") or (look and Held("TURNLEFT"))
    local right = Held("STRAFERIGHT") or (look and Held("TURNRIGHT"))
    local f = (fwd and 1 or 0) - (back and 1 or 0)
    local l = (left and 1 or 0) - (right and 1 or 0)
    if f == 0 and l == 0 then
        -- 키로는 모르겠으면 (패드 · 자동 달리기) 속도로: 뒷걸음은 달리기의 64% 쯤
        local ok, cur, run = pcall(GetUnitSpeed, "player")
        if ok and type(cur) == "number" and type(run) == "number" and not Secret(cur) and not Secret(run) and run > 0 then
            local r = cur / run
            if r > 0.6 and r < 0.69 then return math.pi end
        end
        return 0
    end
    return atan2(l, f)
end
local function Walked(el)
    if fake then return (S.hold and GetTime() < S.hold) and 0 or 9 * el end                                  -- 미리 보기: 저절로 걸어요
    -- 싸우는 중: 보는 쪽을 알 때만 세요 (모르면 제자리에서 몹을 피한 것까지 앞으로 간 걸로 치니까)
    if InCombatLockdown() and not Face() then return 0 end
    if IsPlayerMoving then
        local ok, m = pcall(IsPlayerMoving)
        if ok and not Secret(m) and not m then return 0 end
        if not ok or Secret(m) then return 0 end
    end
    local v = Num(GetUnitSpeed, "player")
    if v and v <= 0 then return 0 end
    v = v or (Held("MOVEBACKWARD") and not Held("MOVEFORWARD") and 4.5) or 7      -- 속도를 숨기면 보통 달리기로
    return v * el
end
-- 보는 쪽을 알 때: 진짜로 그쪽으로 걸어 보고, 가까운 길 위 점을 내 자리로 (되돌아가면 뒤로 가요)
local ROOM = 14      -- 길에서 이만큼까지는 벗어나 있어도 그대로 (통로 폭)
local function Stroll(yd, face)
    local at = S.at
    if not S.wx or math.abs(at - (S.wat or -1e9)) > 1 or S.wt ~= S.track then
        local fl, x, y = SpotAt(S.track, at)
        if not fl then return end
        S.wx, S.wy = ToWorld(fl, x / MAP_W, y / MAP_H)
        S.wt = S.track
        if not S.wx then return end
    end
    S.wx, S.wy = S.wx + yd * math.cos(face), S.wy + yd * math.sin(face)
    -- 지금 자리 앞뒤 45야드 안의 길에서 가장 가까운 점
    local best, bd, bx, by
    for i = 1, #S.track - 1 do
        local a, b = S.track[i], S.track[i + 1]
        if a[1] == b[1] and b[4] > a[4] and b[4] >= at - 45 and a[4] <= at + 45 then
            local ax, ay = ToWorld(a[1], a[2] / MAP_W, a[3] / MAP_H)
            local cx, cy = ToWorld(b[1], b[2] / MAP_W, b[3] / MAP_H)
            local ux, uy = cx - ax, cy - ay
            local f = math.max(0, math.min(1, ((S.wx - ax) * ux + (S.wy - ay) * uy) / math.max(1e-6, ux * ux + uy * uy)))
            local px, py = ax + ux * f, ay + uy * f
            local d = (S.wx - px) ^ 2 + (S.wy - py) ^ 2
            if not bd or d < bd - 1e-9 then best, bd, bx, by = a[4] + (b[4] - a[4]) * f, d, px, py end
        end
    end
    if not best then return end
    bd = math.sqrt(bd)
    if bd > ROOM then S.wx, S.wy = bx + (S.wx - bx) * ROOM / bd, by + (S.wy - by) * ROOM / bd end
    S.at = math.max(0, math.min(S.total, best))
    S.wat = S.at
    S.over = 0
    return true
end
-- 자리를 한 곳이 아니라 여러 곳(점 90개)으로 짐작해요: 점마다 방향 · 빠르기가 조금씩 달라서,
--   넓은 곳에서 굽이를 가로질러도 "길 모양과 맞는" 점들이 살아남아요 (한 점만 끌고 가면 굽이 앞에 걸렸어요)
local SW = { n = 90 }
local rnd = math.random
local function Bell() return (rnd() + rnd() + rnd() + rnd() - 2) * 1.73 end        -- 가운데가 많은 흔들림 (표준편차 1)
local function SwarmTrack()
    if SW.t == S.track then return end
    SW.t, SW.seg = S.track, {}
    for i = 1, #S.track - 1 do
        local a, b = S.track[i], S.track[i + 1]
        if a[1] == b[1] and b[4] > a[4] then
            local ax, ay = ToWorld(a[1], a[2] / MAP_W, a[3] / MAP_H)
            local cx, cy = ToWorld(b[1], b[2] / MAP_W, b[3] / MAP_H)
            if ax and cx then
                local ux, uy = cx - ax, cy - ay
                SW.seg[#SW.seg + 1] = { ax, ay, ux, uy, math.max(1e-6, ux * ux + uy * uy), a[4], b[4], a[1] }
            end
        end
    end
end
local function SwarmSet(at)
    local fl, x, y = SpotAt(S.track, at)
    if not fl then return end
    x, y = ToWorld(fl, x / MAP_W, y / MAP_H)
    if not x then return end
    for i = 1, SW.n do
        SW[i] = { x + Bell() * 4, y + Bell() * 4, at, 1, Bell() * 0.1, 1 + Bell() * 0.04, fl }      -- x, y, 길 위 자리, 무게, 방향 어긋남, 빠르기
    end
    SW.at = at
    return true
end
local function Swarm(yd, face)
    SwarmTrack()
    if #SW.seg == 0 then return end
    if not SW[1] or SW.for_ ~= S.track or math.abs(S.at - (SW.at or -1e9)) > 1 then
        if not SwarmSet(S.at) then return end
        SW.for_ = S.track
    end
    if yd > 0 then
        local wob, sum, sq = 0.05 * math.sqrt(yd), 0, 0
        for i = 1, SW.n do
            local p = SW[i]
            p[5] = p[5] * (1 - 0.01 * yd) + Bell() * wob
            local h, v = face + p[5], yd * p[6]
            p[1], p[2] = p[1] + v * math.cos(h), p[2] + v * math.sin(h)
            local best, bd, bf = p[3], 1e9, p[7]
            for _, g in ipairs(SW.seg) do
                -- 앞으로 160야드까지는 같은 층이면 옆 길로도 옮겨 가요 (계단에서 되돌아 올라가는 길 앞에 걸려 있던 일 · 2026-12 서쪽)
                local near = g[7] >= p[3] - 40 and g[6] <= p[3] + 40
                if g[7] <= (SW.lo or 0) then near = nil end          -- 지난 층의 길은 안 봐요
                if near or (near ~= nil and SW.leap ~= false and g[8] == p[7] and g[6] > p[3] and g[6] <= p[3] + 160) then
                    local f = ((p[1] - g[1]) * g[3] + (p[2] - g[2]) * g[4]) / g[5]
                    if f < 0 then f = 0 elseif f > 1 then f = 1 end
                    local dx, dy = p[1] - g[1] - g[3] * f, p[2] - g[2] - g[4] * f
                    local d = dx * dx + dy * dy + (near and 0 or 70)
                    if d < bd then bd, best, bf = d, g[6] + (g[7] - g[6]) * f, g[8] end
                end
            end
            p[3], p[7] = best, bf
            p[4] = p[4] * math.exp(-yd * math.min(bd, 2500) / 2600)      -- 길에서 멀리 오래 걸을수록 가벼워져요
            sum = sum + p[4]
        end
        if sum < 1e-30 then if not SwarmSet(SW.at) then return end; sum = SW.n end
        for i = 1, SW.n do local p = SW[i]; p[4] = p[4] / sum; sq = sq + p[4] * p[4] end
        if 1 / sq < SW.n * 0.5 then      -- 가벼운 점은 버리고 무거운 점을 나눠요
            local new, c, k = {}, SW[1][4], 1
            local u = rnd() / SW.n
            for i = 1, SW.n do
                while u > c and k < SW.n do k = k + 1; c = c + SW[k][4] end
                local p = SW[k]
                new[i] = { p[1] + Bell(), p[2] + Bell(), p[3], 1 / SW.n, p[5], p[6], p[7] }
                u = u + 1 / SW.n
            end
            for i = 1, SW.n do SW[i] = new[i] end
        end
    end
    -- 가운데 점 (무게의 절반이 앞, 절반이 뒤)
    local l = SW.sort or {}
    SW.sort = l
    for i = 1, SW.n do l[i] = SW[i] end
    table.sort(l, function(a, b) return a[3] < b[3] end)
    local c, w = 0, 0
    for i = 1, SW.n do w = w + l[i][4] end
    for i = 1, SW.n do c = c + l[i][4]; if c >= w / 2 then S.at = math.max(0, math.min(S.total, l[i][3])); break end end
    SW.at, S.over = S.at, 0
    return true
end
-- 그 우두머리 앞의 길 위 자리 · 지금 갈 구간에 없으면 길 전체로 넓혀서 찾아요 (순서와 다르게 도는 파티)
local function BossAt(plan, bs)
    local at = Nearest(S.track, bs[2], bs[3] * MAP_W, bs[4] * MAP_H, 60)
    if at or not plan.tgt or S.door == "all" then return at end
    local full, tot = Track(plan, "all")
    at = Nearest(full, bs[2], bs[3] * MAP_W, bs[4] * MAP_H, 80)
    if not at then Track(plan, S.door) return end
    S.track, S.total, S.door, plan.run.door, S.wx = full, tot, "all", "all", nil
    return at
end
-- 되돌아가기: 우두머리를 잡고 안 잡은 앞 우두머리로 뒤돌아 걸으면 (스트라솔름 후문: 4번까지 잡고 1번으로)
--   지도는 "거기서 다음 우두머리까지"의 길만 들고 있어서 표시가 멈춰 있었어요 → 걸은 방향을 따로 더해 보고, 뒤쪽 길에 더 가까우면 길 전체로 넓혀요
local BK = {}
local function SegDist(track, x, y, a, b)
    local bd, best
    for i = 1, #track - 1 do
        local p, q = track[i], track[i + 1]
        if p[1] == q[1] and q[4] > p[4] and q[4] >= a and p[4] <= b then
            local ax, ay = ToWorld(p[1], p[2] / MAP_W, p[3] / MAP_H)
            local cx, cy = ToWorld(q[1], q[2] / MAP_W, q[3] / MAP_H)
            if ax and cx then
                local ux, uy = cx - ax, cy - ay
                local f = math.max(0, math.min(1, ((x - ax) * ux + (y - ay) * uy) / math.max(1e-6, ux * ux + uy * uy)))
                local d = math.sqrt((x - ax - ux * f) ^ 2 + (y - ay - uy * f) ^ 2)
                if not bd or d < bd then bd, best = d, p[4] + (q[4] - p[4]) * f end
            end
        end
    end
    return bd or 1e9, best
end
local function GoingBack(plan, yd, dir)
    local run = plan.run
    if S.door == "all" then
        -- 길 전체로 넓힌 뒤: 뒤에 안 잡은 우두머리가 있으면 그쪽이 다음 차례 · 다시 앞으로 지나오면 원래대로
        if not run.backAt then return end
        if run.backEnc ~= run.lastEnc then run.backAt, run.turn = nil, nil return end
        local want
        if S.at < run.backAt - 25 then
            local top
            for _, bs in ipairs(plan.bosses) do
                if not DX.StopDone(run, bs) and not DX.Skipped(plan.key, bs) then
                    local at = Nearest(S.track, bs[2], bs[3] * MAP_W, bs[4] * MAP_H, 80)
                    if at and at < run.backAt - 25 and (not top or at > top) then top, want = at, bs[6] end
                end
            end
        elseif S.at < run.backAt + 15 then want = run.turn end
        if want ~= run.turn then
            run.turn = want
            -- 목표가 바뀌어도 자리와 길은 그대로 이어 가요
            local nt = want
            if not nt then local i = DX.NextBoss(run, plan.bosses); nt = i and plan.bosses[i][6] end
            for _, bs in ipairs(plan.bosses) do if bs[6] == nt then run.atFor, run.at, S.keep = bs[5], S.at, true end end
        end
        return
    end
    if not (plan.tgt and dir and yd > 0) or S.at > 45 then if S.at > 45 then BK.t = nil end return end
    if BK.t ~= S.track then
        local fl, x, y = SpotAt(S.track, S.at)
        if fl then x, y = ToWorld(fl, x / MAP_W, y / MAP_H) end
        if not (fl and x) then return end
        BK.t, BK.x, BK.y, BK.fl, BK.n = S.track, x, y, fl, 0
    end
    BK.x, BK.y, BK.n = BK.x + yd * math.cos(dir), BK.y + yd * math.sin(dir), BK.n + yd
    if BK.n < 35 then return end
    local here = SegDist(S.track, BK.x, BK.y, 0, 90)
    if here < 24 then return end
    local s0 = S.track[1]
    local full, tot = Track(plan, "all")
    local at0 = Nearest(full, s0[1], s0[2], s0[3], 60)
    local d, at
    if at0 then d, at = SegDist(full, BK.x, BK.y, at0 - 110, at0 - 12) end
    if not at or d > 30 or d > here - 8 then Track(plan, S.door) return end
    S.track, S.total, S.door, run.door, S.wx = full, tot, "all", "all", nil
    S.at, S.over, S.manual = at, 0, nil
    run.backAt, run.backEnc, run.turn = at0, run.lastEnc, nil
    if ns.DungeonNote then ns.DungeonNote("back", math.floor(at)) end
end
local function TrackFloor(key, plan, el)
    if S.key ~= key then
        S.key, S.floor, S.manual, S.room, S.tgt, S.track, S.seen, S.at = key, nil, nil, nil, nil, nil, nil, 0
    end
    local run = plan.run
    -- 다음 우두머리가 바뀌면 그 앞 우두머리 자리에서 새로 (다시 불러오기 뒤엔 저장해 둔 자리)
    if S.tgt ~= (plan.tgt or false) or not S.track or S.pick ~= plan.pick then
        -- 직팟을 바꿨으면: 지금 서 있는 자리를 새 길 위에서 다시 찾아요
        local ox, oy, of
        if S.track and (S.pick ~= plan.pick or S.keep) and S.at > 0 then of, ox, oy = SpotAt(S.track, S.at) end
        local keep = S.keep; S.keep = nil
        S.pick = plan.pick
        S.tgt = plan.tgt or false
        -- 우두머리를 잡으면 거기서부터 새 길 (다시 들어온 길은 끝)
        if run.atFor and run.atFor ~= (plan.tgt and plan.tgt[5] or "") then run.door = nil end
        S.door = run.door or nil
        S.track, S.total = Track(plan, S.door)
        S.manual = nil
        local id = plan.tgt and plan.tgt[5] or ""
        S.at = (run.atFor == id and tonumber(run.at)) or 0
        S.over = 0
        -- 다 잡은 뒤: 마지막으로 잡은 우두머리 자리에서 이어 가요 (저장해 둔 자리가 있으면 그 자리)
        if not plan.tgt and S.at <= 0 and run.lastEnc then
            for _, bs in ipairs(plan.bosses) do
                for _, e in ipairs(bs[9] or {}) do
                    if e == run.lastEnc then S.at = Nearest(S.track, bs[2], bs[3] * MAP_W, bs[4] * MAP_H, 80) or 0 end
                end
            end
        end
        -- 순서와 다르게 잡았으면 (마지막으로 잡은 우두머리가 지금 길 위에 없음): 길 전체에서 그 우두머리 자리부터
        if plan.tgt and S.at <= 0 and run.lastEnc and not of then
            for _, bs in ipairs(plan.bosses) do
                for _, e in ipairs(bs[9] or {}) do
                    if e == run.lastEnc and not Nearest(S.track, bs[2], bs[3] * MAP_W, bs[4] * MAP_H, 60) then S.at = BossAt(plan, bs) or 0 end
                end
            end
        end
        run.atFor = id
        if of and keep and S.door == "all" then      -- 되돌아가는 길: 같은 길 전체 위라 자리 그대로
            S.at, S.wx = math.min(tonumber(run.at) or S.at, S.total), nil
        elseif of then
            -- 고른 우두머리가 바뀌면 입구부터 이은 길에서 찾아야 지금 자리가 나와요
            local at = Nearest(S.track, of, ox, oy, 40)
            if not at then
                run.door = true; S.door = true
                S.track, S.total = Track(plan, true)
                at = Nearest(S.track, of, ox, oy, 60) or 0
            end
            S.at, S.wx = at, nil
        end
        local fl = SpotAt(S.track, S.at)
        S.floor = fl or S.floor
        S.why = "route"
    end
    -- 우두머리 앞까지 다 걸은 셈인데도 계속 걷고 있으면 = 짐작이 틀렸어요 → 점을 감춰요 (다시 맞춰지면 보여요)
    if not fake then HeadTick(el) end
    local yd = Walked(el)
    local face = not fake and Face() or nil
    local turn = (not fake and yd > 0) and Side() or 0
    if not face then yd = yd * math.cos(turn) end       -- 보는 쪽을 모를 때도 뒷걸음은 뒤로
    -- 지금 층이 길에서 시작되는 자리: 어림한 걸음이 뒤로 밀려도 지난 층으로는 안 돌아가요 (감옥에 들어왔는데 1층으로 바뀌던 일)
    local lo, was0 = 0, SpotAt(S.track, S.at)
    for _, q in ipairs(S.track) do if q[4] > S.at + 0.01 then break end; if q[1] ~= was0 then lo = nil elseif not lo then lo = q[4] end end
    lo = lo or 0
    SW.lo = lo
    if S.total > 0 and not (face and (ns.OldStroll and Stroll or Swarm)(yd, face + turn)) then
        local want, was = S.at + yd, S.at
        S.at = math.max(0, math.min(S.total * 0.97, want))
        if want > S.at + 0.01 then S.over = (S.over or 0) + want - S.at elseif S.at < was then S.over = 0 end
    end
    if lo > 0 and S.at < lo + 1 then S.at = lo + 1; SW.at = S.at; S.wx = nil end      -- 점들은 그대로 둬요 (붙들어 두면 표시가 안 움직여요)
    if not fake then GoingBack(plan, yd, face and face + turn) end
    -- 방 이름이 바뀌면 그 방 자리로
    local rm = not fake and DX.RoomHere(key) or nil
    local rn = rm and rm.name or nil
    if rn ~= S.room then
        S.room = rn
        local from = S.lastRoom
        if rn then S.lastRoom = rn end
        -- 층 이름과 같은 방은 층 전체를 덮어요: 가운데로 옮기지 않아요 (스트라솔름 후문: 문을 따고 나오면 2번 북쪽으로 튀던 일)
        --   어느 방에서 넘어왔는지 알면 두 방이 만나는 곳으로 맞춰요
        local wide = rn and D.floors[rm.floor] and (D.floors[rm.floor].ko == rn or ns.DungeonWide[rn]) and SpotAt(S.track, S.at) == rm.floor
        if wide then
            local e = ns.DungeonRoomIn[key] and ns.DungeonRoomIn[key][rn]
            local at = e and e[1] == from and Nearest(S.track, rm.floor, e[2] * MAP_W, e[3] * MAP_H, 30)
            if at then S.at, S.wx = at, nil end
            S.manual, S.over, S.doorIn = nil, 0, nil
        elseif rn then
            S.manual = nil
            local at = Nearest(S.track, rm.floor, rm.u * MAP_W, rm.v * MAP_H, 60)
            -- 지금 갈 구간에 없는 방이면 (순서와 다르게 도는 파티): 길 전체에서 찾아요 (나락에서 열쇠 문으로 심판장에 갔는데 표시가 감옥에 남던 일)
            if not at and plan.tgt and S.door ~= "all" then
                local tr, tot = Track(plan, "all")
                at = Nearest(tr, rm.floor, rm.u * MAP_W, rm.v * MAP_H, 60)
                if at then S.track, S.total, S.door, run.door, S.wx = tr, tot, "all", "all", nil; S.at = -1e4 else Track(plan, S.door) end
            end
            if at then
                -- 방은 넓어요: 짐작한 자리가 이미 그 방 둘레면 그대로 둬요
                --   문으로 막 들어왔거나 다시 불러온 직후면 자리를 이미 알아요: 입구 이름이 곧 넓은 방 이름이라 방 가운데로 튀던 일 (나락)
                local known = (S.doorIn == "door" and S.at < 90 or S.doorIn == "keep" and S.at > 0) and SpotAt(S.track, S.at) == rm.floor
                if math.abs(at - S.at) > 45 and not known then S.at = at end
                S.over = 0
            end
            S.doorIn = nil
        end
    end
    -- 다음 차례가 아닌 우두머리를 먼저 잡았으면: 표시를 그 자리로
    if not fake and S.enc ~= run.lastEnc then
        local first = S.enc == nil
        S.enc = run.lastEnc or false
        if run.lastEnc and not first then
            for _, bs in ipairs(plan.bosses) do for _, e in ipairs(bs[9] or {}) do
                if e == run.lastEnc then local at = BossAt(plan, bs); if at then S.at, S.over, S.manual, S.wx = at, 0, nil, nil end end
            end end
        end
    end
    -- 우두머리와 싸우는 중이면 그 자리에 붙어 있어요 (길을 벗어나 곧장 걸어 들어가도)
    local ft = not fake and ns.DungeonFight
    if ft and ft.key == key then
        local at = BossAt(plan, ft.s)
        if at then S.at, S.over, S.manual, S.wx = math.max(0, math.min(at, S.total) - 6), 0, nil, nil end
    end
    -- 아는 우두머리 · 희귀 몹이 보이면 그 앞으로
    local sn = not fake and ns.DungeonSeen and ns.DungeonSeen() or nil
    if sn and sn.key == key and sn.s and sn.s ~= S.seen and GetTime() - sn.t < 5 then
        S.seen = sn.s
        local at = BossAt(plan, sn.s)
        if at then
            at = math.max(0, at - 30)
            if math.abs(at - S.at) > 30 then S.at = at end
            S.manual, S.over = nil, 0
        end
    end
    local fl = SpotAt(S.track, S.at)
    -- 방 이름이 알려 준 층이 짐작과 다르면 길에서 그 층이 시작되는 곳으로
    if rm and fl and rm.floor ~= fl then
        for _, p in ipairs(S.track) do if p[1] == rm.floor then S.at = p[4]; fl = p[1]; break end end
    end
    S.on = ((not rm) or rm.floor == fl) and (S.over or 0) < 60          -- 짐작한 자리가 지금 층에 있나 · 믿을 만한가
    -- 손으로 넘겨 본 층은 걷기 시작하고 6초 뒤 내 층으로 돌아와요 (3층에 멈춰 있던 일)
    if S.manual and not fake and not S.big and yd > 0 and GetTime() - (S.manualT or 0) > 6 then S.manual = nil end
    if S.manual then S.floor, S.why = S.manual, "manual"
    elseif rm then S.floor, S.why = rm.floor, "room"
    elseif fl then S.floor, S.why = fl, "walk" end
    S.floor = S.floor or byKey[key].floors[1]
    run.at = math.floor(S.at)
end

----------------------------------------------------------------------
-- 그림판 (작은 것 · 큰 것 따로)
----------------------------------------------------------------------
local function NewView(name, w, h, clip)
    local v = CreateFrame("Frame", name, UIParent)
    v:SetSize(w, h); v:SetFrameStrata("LOW"); v:SetFrameLevel(5); v:EnableMouse(false); v:SetMovable(true); v:SetClampedToScreen(true)
    local box = CreateFrame("Frame", nil, v); box:SetAllPoints(); box:EnableMouse(false)
    if clip and box.SetClipsChildren then box:SetClipsChildren(true) end
    local function Layer(n) local f = CreateFrame("Frame", nil, box); f:SetAllPoints(); f:SetFrameLevel(v:GetFrameLevel() + n); f:EnableMouse(false); return f end
    v.grey, v.art, v.lines, v.pins = Layer(1), Layer(2), Layer(4), Layer(6)
    v.cap = v:CreateFontString(nil, "OVERLAY"); v.sub = v:CreateFontString(nil, "OVERLAY")
    v.pool = { grey = {}, art = {}, line = {}, pin = {}, stair = {}, joint = {}, glow = {} }
    v.used = {}
    v:Hide()
    return v
end
local function Reset(v, keepArt)
    for k, list in pairs(v.pool) do
        if not (keepArt and (k == "art" or k == "grey" or k:find("^[sa]%d"))) then for i = 1, #list do list[i]:Hide() end; v.used[k] = 0 end
    end
end
local function Take(v, k, make)
    v.used[k] = (v.used[k] or 0) + 1
    local o = v.pool[k][v.used[k]]
    if not o then o = make(); v.pool[k][v.used[k]] = o end
    o:Show()
    return o
end

-- 조각 하나 (네 귀퉁이를 돌린 자리로 옮겨 그려요) · P = 지도 픽셀 → 그림판 (가운데 0,0 · 위가 +)
local function Piece(v, kind, p, P, sub)
    if ns.shotLayer and (p[14] or 0) ~= ns.shotLayer then return end          -- 층별 그림 찍기: 겹치는 순서가 이것인 조각만
    local x1, y1 = P(p[2], p[3])                      -- 왼쪽 위
    local x2, y2 = P(p[2], p[3] + p[5])               -- 왼쪽 아래
    local x3, y3 = P(p[2] + p[4], p[3])               -- 오른쪽 위
    local x4, y4 = P(p[2] + p[4], p[3] + p[5])        -- 오른쪽 아래
    local R = v.reach
    if R then
        if math.min(x1, x2, x3, x4) > R[1] or math.max(x1, x2, x3, x4) < -R[1] or math.min(y1, y2, y3, y4) > R[2] or math.max(y1, y2, y3, y4) < -R[2] then return end
    end
    local parent = v[kind]
    local t = Take(v, kind, function() return parent:CreateTexture(nil, "BACKGROUND") end)
    t:SetDrawLayer("BACKGROUND", math.max(-7, math.min(7, sub or 0)))
    ns.TileArt(t, p)
    local cx, cy = (x1 + x4) / 2, (y1 + y4) / 2
    local w, h = 8, 8
    t:SetSize(w, h); t:ClearAllPoints(); t:SetPoint("CENTER", parent, "CENTER", cx, cy)
    t:SetVertexOffset(1, x1 - (cx - w / 2), y1 - (cy + h / 2))
    t:SetVertexOffset(2, x2 - (cx - w / 2), y2 - (cy - h / 2))
    t:SetVertexOffset(3, x3 - (cx + w / 2), y3 - (cy + h / 2))
    t:SetVertexOffset(4, x4 - (cx + w / 2), y4 - (cy - h / 2))
    return t
end
-- 그 층의 그림 조각들 · 미니맵 그림이 없으면 게임 그림 지도 (둘째 값 = true)
local paper = {}
local function ArtOf(floor)
    local info = D.floors[floor]
    local mini = (info and info.mm) or (D.mini and D.mini[floor])
    if mini then return mini, false end
    if not (info and info.tiles) then return nil end
    if not paper[floor] then
        local l = {}
        for i = 1, 12 do
            local row, col = math.floor((i - 1) / 4), (i - 1) % 4
            local w, h = math.min(TILE, MAP_W - col * TILE), math.min(TILE, MAP_H - row * TILE)
            local r, b = w / TILE, h / TILE
            l[i] = { info.tiles[i], col * TILE, row * TILE, w, h, 0, 0, 0, b, r, 0, r, b, 0 }
        end
        paper[floor] = l
    end
    return paper[floor], true
end

local function Seg(v, x1, y1, x2, y2, w, c, a, sub)
    local l = Take(v, "line", function() return v.lines:CreateLine(nil, "ARTWORK") end)
    l:SetDrawLayer("ARTWORK", sub)
    -- 단색으로 그으면 가장자리가 톱니처럼 깨져서, 양옆이 부드러운 그림으로 그어요 (그림의 12/16 이 진짜 굵기)
    l:SetTexture(MEDIA .. "line_soft"); l:SetVertexColor(c[1], c[2], c[3], a); l:SetThickness(w * 16 / 12)
    l:SetStartPoint("CENTER", v.lines, x1, y1); l:SetEndPoint("CENTER", v.lines, x2, y2)
end
local function Dot(v, kind, x, y, z, c, a, sub)          -- 선이 꺾이는 자리를 둥글게 메우기 (joint) · 빛 (glow)
    local t = Take(v, kind, function() local o = v.lines:CreateTexture(nil, "ARTWORK"); o:SetTexture(MEDIA .. (kind == "glow" and "glow_soft" or "dot_soft")); return o end)
    t:SetDrawLayer("ARTWORK", sub); t:SetSize(z, z); t:SetVertexColor(c[1], c[2], c[3], a)
    t:ClearAllPoints(); t:SetPoint("CENTER", v.lines, "CENTER", x, y)
end
local function SegR(v, x1, y1, x2, y2, w, c, a, sub)      -- 양 끝이 둥근 선
    Seg(v, x1, y1, x2, y2, w, c, a, sub)
    local z = w * 32 / 28
    Dot(v, "joint", x1, y1, z, c, a, sub); Dot(v, "joint", x2, y2, z, c, a, sub)
end
local EDGE, GONE, LATER, CORE = { 0.03, 0.05, 0.05 }, { 0.92, 0.89, 0.87 }, { 0.33, 0.6, 0.5 }, { 0.93, 1, 0.97 }
local function PinOf(v)
    return Take(v, "pin", function()
        local f = CreateFrame("Frame", nil, v.pins); f:EnableMouse(false)
        f.rim = f:CreateTexture(nil, "BACKGROUND"); f.rim:SetTexture(MEDIA .. "circle"); f.rim:SetAllPoints()
        f.bg = f:CreateTexture(nil, "BORDER"); f.bg:SetTexture(MEDIA .. "circle"); f.bg:SetPoint("TOPLEFT", 2, -2); f.bg:SetPoint("BOTTOMRIGHT", -2, 2)
        f.fs = f:CreateFontString(nil, "OVERLAY"); f.fs:SetPoint("CENTER", 0, 0)
        f.name = f:CreateFontString(nil, "OVERLAY")
        return f
    end)
end
-- 넓은 방으로 넘어가는 자리 · [던전] = { [방] = { 앞 방, x, y } } (2026-12-30 게임 기록: 장로의 광장 → 이름 없는 골목 → 투쟁의 거리)
ns.DungeonRoomIn = { stratholme_ud = { ["투쟁의 거리"] = { "장로의 광장", 0.6470, 0.5503 } } }
-- 길에는 없지만 알아 두면 좋은 자리 (다른 입구 · 잠긴 문 · 나가는 곳) · { 층, x, y, 이름, 영어 }
ns.DungeonSpots = {
    sunkentemple = { { 220001, 0.5562, 0.0835, "용이 있는 층으로 가는 계단", "Stairs to the dragon level" }, { 220001, 0.4103, 0.0931, "구덩이로 가는 계단", "Stairs to the pit" }, { 220003, 0.5007, 0.5921, "석상 1", "Statue 1" }, { 220003, 0.5029, 0.3330, "석상 2", "Statue 2" }, { 220003, 0.4304, 0.5185, "석상 3", "Statue 3", below = true }, { 220003, 0.5732, 0.5185, "석상 4", "Statue 4" }, { 220003, 0.4304, 0.4002, "석상 5", "Statue 5" }, { 220003, 0.5732, 0.3970, "석상 6", "Statue 6" } },
    diremaul_east = { { 239, 0.2859, 0.849, "남쪽 입구", "South entrance" }, { 239, 0.9214, 0.4545, "동쪽 입구", "East entrance" },
        { 240, 0.4022, 0.4907, "늙은 무쇠껍질이 여는 문", "Door Ironbark opens", door = true }, { 240, 0.2699, 0.5694, "나가는 곳", "Way out" } },
    shapersterrace = { { 1030011, 0.0558, 0.4480, "서쪽 문", "Western Gates", door = true } },
}
-- 길이 여러 번 지나가는 넓은 들판: 이름이 떠도 가운데로 옮기지 않아요 (구체자의 정원)
ns.DungeonWide = { ["저주받은 자의 전당"] = true, ["뱀의 전당"] = true, ["희생의 구덩이"] = true, ["검은아귀 숲"] = true, ["해골주둥이의 숲"] = true, ["신록의 평원"] = true, ["교감의 길"] = true }
-- 층이 바뀌지만 계단이 아니라 방 문인 자리 (직접 가 본 곳만) · [층] = { x, y, ... }
ns.DungeonDoors = {
    [1029741] = { 0.5331, 0.3738, 0.6834, 0.3301, 0.7510, 0.4973 }, [1029742] = { 0.5622, 0.7626, 0.8210, 0.6596 }, [1029743] = { 0.3163, 0.9387, 0.3086, 0.2886 }, [1029744] = { 0.7132, 0.3576 },     -- 검은아귀 요새
    [239] = { 0.4713, 0.6323 }, [240] = { 0.6054, 0.8224 },     -- 혈투의 전장 동쪽: 레스텐드리스 방 동쪽 문
    [236] = { 0.4199, 0.3587, 0.2939, 0.4290 }, [238] = { 0.7672, 0.3984 }, [237] = { 0.5933, 0.3094 },
    [306] = { 0.6681, 0.3295 }, [307] = { 0.6205, 0.2909, 0.2862, 0.3334 }, [308] = { 0.2827, 0.2425 },     -- 스칼로맨스: 성골 보관실 → 소환의 방 → 잔다이스
    [242] = { 0.41, 0.635 }, [243] = { 0.416, 0.905 },     -- 검은바위 나락: 동쪽 주둔지 문 (어둠괴철로 열쇠 · 2026-12-30 직접 확인)
        -- 혈투의 전장 서쪽: 텐드리스 안마당 → 명가의 궁정
}
function ns.IsDungeonDoor(floor, x, y)
    local d = ns.DungeonDoors[floor]
    for i = 1, d and #d or 0, 2 do if math.abs(d[i] - x) < 0.015 and math.abs(d[i + 1] - y) < 0.02 then return true end end
    return false
end
local function StairOf(v)
    return Take(v, "stair", function()
        local f = CreateFrame("Frame", nil, v.pins); f:EnableMouse(false)
        f.rim = f:CreateTexture(nil, "BACKGROUND"); f.rim:SetAllPoints()
        f.bg = f:CreateTexture(nil, "BORDER"); f.bg:SetColorTexture(0.07, 0.11, 0.1, 1); f.bg:SetPoint("TOPLEFT", 1.5, -1.5); f.bg:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
        f.st = {}
        for i = 1, 3 do f.st[i] = f:CreateTexture(nil, "ARTWORK") end
        f.door = f:CreateTexture(nil, "ARTWORK"); f.door:SetTexture("Interface\\AddOns\\LeelMap\\media\\med_door"); f.door:SetPoint("TOPLEFT", 2, -2); f.door:SetPoint("BOTTOMRIGHT", -2, 2)
        f.fs = f:CreateFontString(nil, "OVERLAY")
        f.no = f:CreateFontString(nil, "OVERLAY"); f.no:SetPoint("CENTER", 0, 0); f.no:SetTextColor(1, 1, 1)
        return f
    end)
end
-- 층을 넘는 곳들: 같은 계단을 여러 번 지나도 하나로 · { {층, u, v}, {층, u, v}, no = "A", now = 지금 탈 쪽 }
function ns.DungeonGates(plan)
    if plan.gates and plan.gatesAt == math.floor(S.at or 0) and plan.gatesDoor == S.door then return plan.gates end
    local l = {}
    local function Close(a, f, x, y) return a[1] == f and math.abs(a[2] - x) < 0.02 and math.abs(a[3] - y) < 0.03 end
    for i = 1, #plan.legs - 1 do
        local a, b = plan.legs[i], plan.legs[i + 1]
        if a.floor ~= b.floor and #a.pts >= 2 and #b.pts >= 2 then
            local x1, y1, x2, y2 = a.pts[#a.pts - 1], a.pts[#a.pts], b.pts[1], b.pts[2]
            local g, side
            for _, q in ipairs(l) do
                if Close(q[1], a.floor, x1, y1) and Close(q[2], b.floor, x2, y2) then g, side = q, 1
                elseif Close(q[2], a.floor, x1, y1) and Close(q[1], b.floor, x2, y2) then g, side = q, 2 end
            end
            if not g then g, side = { { a.floor, x1, y1 }, { b.floor, x2, y2 } }, 1; l[#l + 1] = g end
            local now = b.st == "now"
            if S.on and plan == S.plan and a.ends and plan.tgt then now = b.ends ~= nil and a.ends >= (S.at or 0) - 5 and a.ends <= (plan.goal or 1e9) end
            if now and not g.now then g.now = side end
        end
    end
    if #l > 1 then for i, g in ipairs(l) do g.no = string.char(64 + math.min(i, 26)) end end
    plan.gates, plan.gatesAt, plan.gatesDoor = l, math.floor(S.at or 0), S.door
    return l
end
-- 그 너머가 어디인지: "2층 · 동쪽 주둔지" (직접 적어 둔 이름 → 가까운 방 이름 → 층 이름)
local GATENAME = {
    -- 가라앉은 사원
    [220001] = { { 0.3984, 0.2831, "석상 복도로 내려가는 계단", "Stairs down to the statue ring" }, { 0.4069, 0.0950, "구덩이로 가는 나선 계단", "Spiral stairs to the pit" }, { 0.4188, 0.4577, "용이 있는 곳으로 뛰어내리기", "Jump down to the dragons" } },
    [220] = { { 0.4240, 0.4577, "발코니", "Balconies" } },
    [220003] = { { 0.3984, 0.2831, "입구 · 트롤 복도", "Entrance · troll ring" }, { 0.4069, 0.0950, "입구로 올라가는 나선 계단", "Spiral stairs up to the entrance" } },
    [1029741] = { { 0.5331, 0.3738, "썩어가는 소굴", "Festering Grotto" }, { 0.6834, 0.3301, "소굴 출구", "Grotto exit" }, { 0.7510, 0.4973, "요새 입구", "Hold entrance" } },
    [1029742] = { { 0.5622, 0.7626, "소굴 입구", "Grotto entrance" }, { 0.8210, 0.6596, "해골주둥이의 숲", "Bonesnout's Thicket" } },
    [1029743] = { { 0.3163, 0.9387, "숲으로 나가는 문", "Out to the grove" }, { 0.3086, 0.2886, "장로의 나락", "Depths of the Elders" }, { 0.2886, 0.7531, "뛰어내리는 구덩이", "Jump down here" } },
    [1029744] = { { 0.7132, 0.3576, "몰락한 숲의 나락", "Depths of the Fallen Grove" }, { 0.5240, 0.8641, "굴의 나락", "Depths of the Burrow" } },
    [1029745] = { { 0.6475, 0.3158, "뛰어내리는 구멍", "Hole to jump into" } },
    [242] = { { 0.4096, 0.6354, "검은무쇠 대로", "Dark Iron Highway" }, { 0.4417, 0.629, "법의 심판장", "Ring of Law" }, { 0.545, 0.374, "불의군주 인센디우스", "Lord Incendius" } },
    [243] = { { 0.4156, 0.9051, "동쪽 주둔지", "East Garrison" }, { 0.4341, 0.8995, "동쪽 주둔지", "East Garrison" }, { 0.5443, 0.6735, "검은 금고", "The Black Vault" } },
    -- 스칼로맨스 (2026-12-30: 문 · 계단 자리를 미니맵 그림과 층끼리 실제 좌표로 맞춤)
    [239] = { { 0.4713, 0.6323, "레스텐드리스", "Lethtendris" } }, [240] = { { 0.6054, 0.8224, "히드로스폰", "Hydrospawn" } },
    [306] = { { 0.6681, 0.3295, "성골 보관실", "The Reliquary" } },
    [307] = { { 0.6205, 0.2909, "소환의 방", "Chamber of Summoning" }, { 0.2862, 0.3334, "소환의 방", "Chamber of Summoning" }, { 0.2921, 0.8867, "소환의 방", "Chamber of Summoning" },
        { 0.452, 0.8826, "스칼로맨스 강당", "The Viewing Room" }, { 0.6104, 0.6325, "스칼로맨스 강당", "The Viewing Room" } },
    [308] = { { 0.2827, 0.2425, "잔다이스 바로브", "Jandice Barov" }, { 0.2832, 0.8419, "대형 납골당", "The Great Ossuary" }, { 0.6055, 0.569, "교장의 연구실", "Headmaster's Study" }, { 0.6977, 0.4661, "연구실 위층", "Upper Study" } },
    [309] = { { 0.459, 0.5857, "연구소", "The Laboratory" }, { 0.6512, 0.3008, "간들링 · 납골당", "Gandling · vaults" } },
}
function ns.GateName(key, e, door)
    local dg, nm = byKey[key], nil
    local bd
    for _, g in ipairs(GATENAME[e[1]] or {}) do local d = math.abs(g[1] - e[2]) + math.abs(g[2] - e[3]); if d < 0.03 and (not bd or d < bd) then nm, bd = Pick(g[3], g[4]), d end end
    if not nm then
        for _, r in ipairs(D.rooms[key] or {}) do
            local d = r[3] == e[1] and math.sqrt((r[4] - e[2]) ^ 2 + (r[5] - e[3]) ^ 2)
            if d and d < 0.1 and (not bd or d < bd) then nm, bd = Pick(r[1], r[2]), d end
        end
    end
    local info = D.floors[e[1]]
    nm = nm or info and Pick(info.ko, info.en) or ""
    if dg and #dg.floors > 1 then nm = (T("%d층")):format(FloorNo(key, e[1])) .. " · " .. nm end
    return door and nm .. " (" .. T("문") .. ")" or nm
end
-- "안마당" → "안마당으로" · "굴" → "굴로"
local function Toward(ko, en, door)
    if not IsKo() and en and en ~= "" then return (T("%s 쪽으로")):format(en) end
    local a, b, c = ko:byte(-3, -1)
    local tail = "(으)로"
    if a and b and c and a >= 0xEA and a <= 0xED then
        local code = (a - 0xE0) * 4096 + (b - 0x80) * 64 + (c - 0x80) - 0xAC00
        if code >= 0 and code < 11172 then local j = code % 28; tail = (j == 0 or j == 8) and "로" or "으로" end
    end
    return (door and "문 · " or "계단 · ") .. ko .. tail
end

-- 이 층 길에서: 처음 들어오는 점 · 길 전체 가운데
local turnCache = {}
local function EntryTurn(key, floor)
    local ck = key .. floor
    if turnCache[ck] then return turnCache[ck] end
    local sx, sy, n, x0, y0, xe, ye = 0, 0, 0, nil, nil, nil, nil
    for _, p in ipairs(ns.RouteOf(key).main) do
        if p[1] == floor then
            local pts = p[4]
            for j = 1, #pts - 1, 2 do
                local x, y = pts[j] * MAP_W, pts[j + 1] * MAP_H
                x0, y0 = x0 or x, y0 or y; xe, ye = x, y
                sx, sy, n = sx + x, sy + y, n + 1
            end
        end
    end
    local a = 0
    if n > 1 then
        local dx, dy = sx / n - x0, sy / n - y0
        if dx * dx + dy * dy < 40 * 40 then dx, dy = xe - x0, ye - y0 end   -- 한 바퀴 도는 길: 끝나는 쪽
        if dx ~= 0 or dy ~= 0 then a = -atan2(dx, -dy) end                  -- 가는 쪽이 위로 오게 (시계 방향 각)
    end
    turnCache[ck] = a
    return a
end
local function TurnOf(key, floor)
    local mode = DB().doverDir or "north"
    if mode == "north" then return -NorthTurn(floor) end
    if mode == "face" and GetPlayerFacing then
        local ok, f = pcall(GetPlayerFacing)
        if ok and type(f) == "number" and not Secret(f) then return f - NorthTurn(floor), true end
    end
    return EntryTurn(key, floor)
end

-- 모형 지도: 미니맵 그림을 비스듬히 눕히고 아래로 어두운 그림을 겹쳐 두께를 줘요 · 여러 층은 위아래로 쌓아요
--   층의 진짜 높이는 자료에 없어서 층 순서와 보기 좋은 간격으로만 놓아요
local ONEFLOOR = { blackrockdepths = true, lowerblackrock = true }
-- 층마다 다르게 벌리기 (가장 큰 층 높이의 몇 배 아래): 검은아귀 = 숲 아래 소굴 · 오른쪽에 요새 네 층
local STACKZ = { sunkentemple = { 0.5, 1.17, 1.93 }, blackmawhold = { 0.5, 1.86, 1.42, 2.5, 2.95, 3.36 } }
local STACKGAP = { diremaul_east = 0.93 }          -- 위아래 층이 바로 겹치는 던전은 더 벌려요 (동쪽: 정원이 둘레 복도 바로 밑)
local UPWARD = { shadowfang = true, blackwinglair = true, lowerblackrock = true, upperblackrock = true }          -- 위로 올라가는 던전: 첫 층이 맨 아래
local function Tier(v, i)
    if v["s" .. i] then return end
    for j, n in ipairs({ "s", "a" }) do
        local f = CreateFrame("Frame", nil, v.art:GetParent()); f:SetAllPoints(); f:EnableMouse(false)
        f:SetFrameLevel(v:GetFrameLevel() + 2 + i * 2 + j)
        v[n .. i] = f; v.pool[n .. i] = {}
    end
end
-- 블렌더로 깎은 모형 그림 (미니맵 그림을 입혀 렌더링): top = 작은 지도 (살짝 기울임) · big = 큰 지도 · 그림 이름, 크기, 지도 픽셀 → 그림 픽셀 (6개)
local shot = false          -- 모형을 만들 그림 찍기: 평평하게 · 길과 글자 없이 · 검은 바탕
local MODEL = {
    [235] = { top = { "dmb_2352_top", 1136, 975, 1.89669, 0.00000, -398.20385, 0.00000, 1.65017, -90.81697, 10.489 },          -- 끝 숫자 = 높이 1 만큼 올릴 그림 픽셀
              big = { "dmb_2353_big", 1541, 992, 2.24821, 0.58649, -617.73415, -0.44711, 1.71391, 94.78912, 16.866 } },
    [236] = { top = { "dmb_w1_top", 1133, 658, 1.36318, 0.00000, -172.10143, 0.00000, 1.18600, -95.81313, 9.701 },
              stack = { "dmb_w1_stack", 1162, 606, 1.17515, 0.44211, -198.71444, -0.26519, 0.70489, 180.58511, 14.501 } },
    [237] = { top = { "dmb_w2_top", 738, 1005, 2.02692, 0.00000, -534.40294, 0.00000, 1.76346, -83.44519, 11.594 },
              stack = { "dmb_w2_stack", 854, 768, 1.74733, 0.65737, -505.47845, -0.39431, 1.04811, 206.52824, 17.330 } },
    [238] = { top = { "dmb_238_top", 1124, 745, 1.51359, 0.00000, -196.56835, 0.00000, 1.31686, -68.45091 },
              stack = { "dmb_238_stack", 874, 629, 1.30481, 0.49089, -339.63396, -0.29445, 0.78267, 218.67932 } },
    [239] = { top = { "dmb_e1_top", 1138, 542, 1.23172, 0.00000, -62.06195, 0.00000, 1.07162, -108.93219, 9.511 },
              stack = { "dmb_e1_stack", 1312, 578, 1.36667, 0.51416, -194.17091, -0.30841, 0.81977, 109.00533, 18.299 } },
    [240] = { top = { "dmb_e2_top", 992, 1012, 1.97718, 0.00000, -495.17050, 0.00000, 1.72019, -84.31600, 11.709 },
              stack = { "dmb_e2_stack", 1104, 967, 2.19379, 0.82534, -816.22915, -0.49506, 1.31591, 265.59103, 22.528 } },
    [242] = { top = { "dmb_242_top", 1035, 1002, 2.00941, 0.00000, -358.49589, 0.00000, 1.74823, -181.95286 },
              stack = { "dmb_242_stack", 944, 833, 1.99207, 0.74945, -604.90599, -0.44954, 1.19491, 179.11683 } },
    [243] = { top = { "dmb_243_top", 1047, 1009, 1.69513, 0.00000, -555.82463, 0.00000, 1.47480, 6.77045 },
              stack = { "dmb_243_stack", 805, 850, 1.68050, 0.63223, -839.71816, -0.37923, 1.00802, 327.15076 } },
    [250] = { top = { "dmb_l250_top", 1023, 1002, 4.73656, 0.00000, -2198.31756, 0.00000, 4.12091, -1199.64190, 16.303 },
              stack = { "dmb_l250_stack", 965, 717, 4.08322, 1.53616, -2468.94767, -0.92144, 2.44925, -92.00634, 24.370 } },
    [251] = { top = { "dmb_l251_top", 959, 1034, 5.51535, 0.00000, -2719.07598, 0.00000, 4.79847, -1578.60306, 18.984 },
              stack = { "dmb_l251_stack", 957, 718, 4.75458, 1.78874, -3085.08204, -1.07294, 2.85195, -283.80544, 28.377 } },
    [252] = { top = { "dmb_l252_top", 1119, 773, 3.30031, 0.00000, -1131.24422, 0.00000, 2.87134, -687.02029, 11.360 },
              stack = { "dmb_l252_stack", 1024, 595, 2.84508, 1.07036, -1367.41136, -0.64204, 1.70657, 26.02604, 16.981 } },
    [253] = { top = { "dmb_l253_top", 1073, 1003, 3.52185, 0.00000, -848.78804, 0.00000, 3.06409, -624.16530, 12.122 },
              stack = { "dmb_l253_stack", 920, 706, 3.03606, 1.14221, -1026.49814, -0.68513, 1.82113, 8.54247, 18.120 } },
    [254] = { top = { "dmb_l254_top", 1105, 832, 4.63464, 0.00000, -1529.86369, 0.00000, 4.03224, -1564.01564, 15.952 },
              stack = { "dmb_l254_stack", 1083, 497, 3.67315, 1.38189, -1812.27687, -0.82890, 2.20327, -505.15811, 21.923 } },
    [255] = { top = { "dmb_l255_top", 1101, 388, 4.91873, 0.00000, -1933.89013, 0.00000, 4.27941, -1545.56683, 16.930 },
              stack = { "dmb_l255_stack", 1016, 393, 4.24026, 1.59524, -2305.10148, -0.95688, 2.54345, -319.05190, 25.308 } },
    [1030011] = { top = { "dmb_s1_top", 1120, 626, 1.13329, 0.03914, 2.57752, 0.04009, 1.00217, -39.88193, 9.648 },
                  big = { "dmb_s1_big", 1589, 592, 1.44167, 0.42751, -59.39295, -0.23949, 1.09557, 37.18143, 16.475 } },
    [1029741] = { top = { "dmb_b1_top", 1107, 891, 1.69041, -0.10247, -206.65781, 0.12965, 1.77361, -212.03756, 11.323 },
                  stack = { "dmb_b1_stack", 996, 511, 1.38415, 0.52662, -351.40885, -0.23149, 0.98745, -10.91974, 15.561 } },
    [1029742] = { top = { "dmb_b2_top", 1120, 635, 1.51820, -0.01768, -161.38496, 0.00498, 1.34782, -122.50991, 11.351 },
                  stack = { "dmb_b2_stack", 949, 413, 1.20494, 0.44790, -274.64928, -0.26881, 0.73963, 149.83202, 15.599 } },
    [1029743] = { top = { "dmb_b3_top", 1121, 964, -0.05950, -2.09643, 1359.78337, 1.78593, 0.02116, -111.99271, 11.215 },
                  stack = { "dmb_b3_stack", 1005, 481, 0.56490, -1.65426, 941.75175, 0.98650, 0.38651, -202.72404, 15.412 } },
    [1029744] = { top = { "dmb_b4_top", 1116, 981, 0.04701, -2.05644, 1219.72085, 1.91937, 0.06067, -624.88142, 12.702 },
                  stack = { "dmb_b4_stack", 1007, 473, 0.69505, -1.60902, 648.11087, 1.04036, 0.40094, -464.67987, 17.455 } },
    [1029745] = { top = { "dmb_b5_top", 1119, 662, 0.11385, -2.03632, 1320.00042, 1.81344, 0.16931, -656.28094, 11.305 },
                  stack = { "dmb_b5_stack", 909, 495, 0.71172, -1.55585, 686.68368, 0.97053, 0.45670, -404.41885, 15.536 } },
    [1029746] = { top = { "dmb_b6_top", 1122, 906, -2.62877, 0.59146, 1843.28381, -0.50177, -2.15093, 1497.03613, 10.520 },
                  stack = { "dmb_b6_stack", 1082, 399, -2.25538, -0.26839, 1903.19382, 0.19598, -1.28108, 539.42931, 14.457 } },
    -- 가라앉은 사원 모형
    [220001] = { top = { "dmb_t1_top", 691, 1014, 2.10740, 0.00000, -714.05632, 0.00000, 1.83348, 21.01348, 11.100 },
                 stack = { "dmb_t1_stack", 666, 618, 1.67020, 0.62835, -690.28375, -0.37691, 1.00184, 215.76046, 15.254 } },
    [220] = { top = { "dmb_t2_top", 1131, 953, 1.65129, 0.00000, -264.39513, 0.00000, 1.43666, -15.39499, 10.607 },
                 stack = { "dmb_t2_stack", 991, 566, 1.30872, 0.49236, -322.21321, -0.29533, 0.78501, 175.10855, 14.577 } },
    [220003] = { top = { "dmb_t3_top", 760, 1003, 2.32749, 0.00000, -787.27515, 0.00000, 2.02497, -33.08267, 12.259 },
                 stack = { "dmb_t3_stack", 717, 606, 1.84463, 0.69398, -765.05745, -0.41627, 1.10647, 201.90717, 16.848 } },
    [1002295] = { top = { "dmb_u1_top", 974, 1035, 7.28781, 0.00000, -2103.72351, 0.00000, 6.34056, -432.33239, 21.087 },
              stack = { "dmb_u1_stack", 1031, 711, 6.28256, 2.36358, -2058.56859, -1.41775, 3.76848, 300.32536, 31.521 } },
    [1002296] = { top = { "dmb_u2_top", 714, 1003, 5.43227, 0.00000, -1446.10249, 0.00000, 4.72619, -617.83507, 15.179 },
              stack = { "dmb_u2_stack", 861, 612, 4.68296, 1.76179, -1487.40374, -1.05678, 2.80899, -2.19275, 22.690 } },
    [1002297] = { top = { "dmb_u3_top", 1114, 959, 2.83100, 0.00000, -781.19320, 0.00000, 2.46303, 13.92913, 12.959 },
              stack = { "dmb_u3_stack", 1103, 776, 2.44050, 0.91815, -809.23613, -0.55074, 1.46389, 351.56071, 19.371 } },
    [213] = { top = { "dmb_213_top", 647, 658, 1.13209, 0.00000, -246.74443, 0.00000, 0.98495, 15.40895 },
              big = { "dmb_213_big", 906, 904, 1.63326, 0.58797, -629.67451, -0.41122, 1.14229, 290.35123 } },
    [306] = { top = { "dmb_306_top", 677, 282, 1.03448, 0.00000, -224.63426, 0.00000, 0.90002, -180.86707 },
              stack = { "dmb_306_stack", 804, 342, 1.11473, 0.41938, -351.82032, -0.25156, 0.66865, 68.44982 } },
    [307] = { top = { "dmb_307_top", 444, 592, 1.07846, 0.00000, -256.59627, 0.00000, 0.93828, -23.74491 },
              stack = { "dmb_307_stack", 581, 516, 1.16212, 0.43721, -361.85658, -0.26225, 0.69708, 124.30412 } },
    [308] = { top = { "dmb_308_top", 677, 463, 0.89510, 0.00000, -196.75147, 0.00000, 0.77876, -29.10515 },
              stack = { "dmb_308_stack", 771, 449, 0.96455, 0.36288, -286.01160, -0.21766, 0.57857, 134.59349 } },
    [309] = { top = { "dmb_309_top", 530, 595, 1.04212, 0.00000, -363.41419, 0.00000, 0.90667, -11.22246 },
              stack = { "dmb_309_stack", 482, 540, 1.12297, 0.42248, -576.86266, -0.25342, 0.67359, 171.81593 } },
    [318] = { top = { "dmb_318_top", 718, 717, 1.36353, 0.00000, -431.20885, 0.00000, 1.18630, -17.92427 },
              big = { "dmb_318_big", 1074, 856, 1.88482, 0.49169, -665.12190, -0.37484, 1.43688, 207.69897 } },
    [317] = { top = { "dmb_317_top", 1022, 596, 1.11278, 0.00000, -20.64278, 0.00000, 0.96814, -2.56796 },
              big = { "dmb_317_big", 1129, 704, 1.25620, 0.32770, -135.29155, -0.24982, 0.95766, 180.60976 } },
}
-- 높낮이 (지도 픽셀 네모 · 위쪽 끝 높이 · 아래쪽 끝 높이): 모형에서 올린 만큼 길 · 번호 · 내 자리도 같이 올려요 · 뒤에 적은 네모가 이겨요
--   높이는 자료에 없어서 지도 그림의 계단 자리를 보고 어림했어요 · up = 올라가는 화살표 (자리 두 점)
local HILL = {
    -- 가라앉은 사원 (2026-12-31 · 높이는 어림): 1 둘레 복도 · 발코니 · 입구 · 2 희생의 구덩이 · 3 석상 복도 · 앙금의 구덩이
    [220001] = {
        { 484.6, 506.9, -8.3, 8.8, -0.6, -0.6 },
        { 484.6, 506.9, 8.8, 79.3, -1, -1.4 },
        { 431.2, 579.5, 79.3, 148.9, -1.4, -1.4 },
        { 441.9, 467.5, 148.9, 162.6, -1.4, -1.4 },
        { 390.6, 431.2, 55.8, 119.9, -2, -1.4 },
        { 579.5, 617.1, 40.8, 124.1, -2, -1.4 },
        { 375.7, 414.6, 139.1, 190.4, -0.7, -1.4 },
        { 390.6, 457.3, 94.2, 142.1, -0.7, -0.7 },
        { 457.3, 485.5, 119.9, 150.6, -0.7, 0, x = 1 },
        { 424.8, 467.5, 142.1, 179.7, -0.7, -0.7 },
        { 593.6, 657.7, 109.2, 167.7, -0.7, -0.7 },
        { 621.4, 644.9, 167.7, 205.3, -0.7, 0 },
        { 595.8, 617.1, 167.7, 192.5, -0.7, -0.7 },
        { 570.1, 595.8, 196.8, 224.6, -0.7, -0.7 },
        { 521.0, 548.7, 455.3, 485.3, 0, -0.7 },
        { 548.7, 617.1, 470.3, 519.4, -0.7, -0.7 },
        { 548.7, 589.3, 445.5, 470.3, -0.7, -0.7 },
        { 360.7, 392.8, 404.1, 440.4, 0, -0.7 },
        { 345.8, 407.7, 440.4, 500.2, -0.7, -0.7 },
        { 405.6, 424.8, 425.4, 461.8, -0.7, -0.7 },
        { 383.4, 411.1, 231.0, 278.0, 0, -0.7 },
        { 377.8, 399.2, 278.0, 297.2, -0.7, -0.7 },
        { 594.9, 624.8, 333.5, 376.3, -0.7, 0 },
        { 610.7, 624.8, 318.6, 333.5, -0.7, -0.7 },
        { 430.4, 474.8, 196.4, 235.7, -0.7, -0.7 },
        { 530.8, 575.2, 196.4, 235.7, -0.7, -0.7 },
        { 367.5, 412.0, 286.1, 325.4, -0.7, -0.7 },
        { 586.4, 630.8, 286.1, 325.4, -0.7, -0.7 },
        { 430.4, 474.8, 373.7, 413.0, -0.7, -0.7 },
        { 530.8, 575.2, 373.7, 413.0, -0.7, -0.7 },
        slope = true, up = { { 403.4, 184.8, 411.1, 142.1 }, { 459.9, 129.3, 475.2, 146.4 }, { 635.1, 173.3, 629.9, 203.2 }, { 558.1, 488.2, 527.4, 458.3 }, { 373.5, 438.2, 378.7, 405.3 }, { 388.5, 277.1, 405.6, 237.4 }, { 617.1, 335.7, 598.3, 372.9 } },
    },
    [220] = {
        { 484.6, 612.8, 30.1, 79.3, 0.8, 0.8 },
        { 484.6, 521.0, 79.3, 179.7, 0.8, 0 },
        slope = true, up = { { 501.7, 171.2, 501.7, 90.0 } },
    },
    [220003] = {
        { 375.7, 420.5, 119.9, 205.3, 0.55, 0.55 },
        { 420.5, 435.5, 118.6, 162.6, 0.4, 0 },
        { 553.0, 600.0, 243.8, 286.5, -0.35, -0.35 },
        { 441.9, 563.7, 243.8, 367.7, -1.5, -1.5 },
        { 488.9, 518.0, 241.7, 278.8, -0.95, -1.5 },
        { 482.5, 524.0, 147.6, 241.7, -1, -1 },
        { 486.8, 516.7, 79.3, 147.6, -0.9, -1 },
        { 424.8, 516.7, 32.3, 79.3, -0.9, -0.9 },
        { 392.8, 424.8, 40.8, 124.1, -0.3, -0.3 },
        { 424.8, 472.7, 79.3, 124.1, -0.6, -0.6 },
        slope = true, up = { { 503.4, 277.1, 503.4, 243.8 } },
    },
    -- 검은아귀 요새 (2026-12-31 · 높이는 어림): 더럽혀진 봉우리 오르막 · 해골주둥이의 숲 · 거수의 홀
    [1029741] = {
        { 494.3, 567.0, 382.7, 504.6, 0, 0.35 },
        { 336.8, 517.6, 514.2, 551.1, 0.65, 0.35, x = 1 },
        { 309.6, 363.7, 424.4, 525.6, 0.95, 0.65 },
        { 356.6, 505.5, 408.5, 495.2, 1.05, 1.05 },
        { 576.5, 751.9, 229.7, 321.8, -0.55, -0.55 },
        { 603.1, 764.8, 352.6, 536.1, -0.55, -0.55 },
        { 550.0, 607.9, 368.0, 432.4, 0, -0.55 },
        { 562.8, 614.8, 435.1, 545.2, -0.55, -0.55 },
        slope = true, up = { { 526.9, 389.4, 522.8, 494.2 }, { 481.6, 531.5, 377.6, 540.4 }, { 334.8, 523.0, 330.3, 449.2 } },
    },
    [1029743] = {
        { 333.1, 364.8, 271.0, 319.9, -0.8, 0 },
        { 280.0, 368.5, 177.5, 273.3, -0.8, -0.8 },
        slope = true, up = { { 350.9, 273.9, 344.4, 312.0 } },
    },
    [1029745] = {
        { 329.2, 461.7, 487.8, 559.4, 0.95, 0.15, x = 1 },
        slope = true, up = { { 410.2, 500.2, 357.9, 521.5 } },
    },
    -- 구체자의 정원 (2026-12-31 · 높이는 어림): 잉걸불 산길 · 섬 다리 · 입구 절벽
    [1030011] = {
        { 97.6, 131.4, 393.4, 453.2, 0, 1.1 },
        { 95.5, 236.1, 454.6, 483.0, 1.1, 1.1 },
        { 132.7, 237.3, 415.8, 449.0, 1.1, 1.1 },
        { 730.2, 756.3, 315.8, 358.2, 0.35, 0.35 },
        slope = true, up = { { 126.4, 399.7, 110.4, 422.1 }, { 108.8, 427.6, 111.5, 449.2 } },
    },
    -- 혈투의 전장 동쪽 (2026-12-30): 레스텐드리스 · 제브림의 단 · 내려가는 고리 · 알진 원형 비탈 (높이는 어림)
    [239] = {
        { 412.0, 470.7, 293.2, 382.5, 1.5, 1.5 },
        { 434.7, 448.8, 381.7, 445.9, 1.5, 0 },
        { 708.0, 777.7, 278.3, 319.0, 1.1, 1.1 },
        { 717.4, 744.0, 304.9, 319.0, 1.1, 0, x = 1 },
        up = { { 441.7, 442.0, 441.7, 415.4 }, { 441.7, 412.2, 441.7, 387.2 }, { 744.0, 312.0, 718.9, 312.0 } },
    },
    [240] = {
        { 603.6, 649.3, 538.6, 581.8, 2.4, 1.6 },
        { 603.6, 649.3, 581.8, 626.9, 1.6, 0.8 },
        { 564.0, 603.6, 583.0, 626.9, 0, 0.8, x = 1 },
        { 547.2, 603.0, 437.7, 518.2, 1.5, 1.5 },
        { 603.0, 630.1, 453.3, 468.9, 1.5, 1.5 },
        { 610.9, 630.1, 356.6, 453.3, 0.3, 1.5 },
        { 574.8, 610.9, 340.4, 356.6, 0.3, 0.3 },
        { 574.8, 585.0, 356.6, 372.8, 0.3, 0 },
        { 395.8, 449.9, 182.4, 209.4, 2, 2, x = 1 },
        { 395.8, 410.9, 209.4, 327.2, 2, 0.6 },
        { 380.8, 425.9, 327.2, 371.6, 0.6, 0 },
        { 449.9, 503.9, 68.3, 299.5, 2, 1.66, x = 1 },
        { 503.9, 678.1, 68.3, 327.8, 1.66, 0.1, x = 1 },
        { 559.7, 628.4, 141.0, 154.2, 0, 0 },
        { 538.7, 649.4, 154.2, 167.4, 0, 0 },
        { 528.3, 659.7, 167.4, 180.6, 0, 0 },
        { 523.7, 664.4, 180.6, 193.8, 0, 0 },
        { 523.7, 664.4, 193.8, 207.0, 0, 0 },
        { 528.3, 659.7, 207.0, 220.3, 0, 0 },
        { 538.7, 649.4, 220.3, 233.5, 0, 0 },
        { 559.7, 628.4, 233.5, 246.7, 0, 0 },
        { 636.1, 678.1, 179.4, 207.0, 0, 0, x = 1 },
        { 678.1, 747.2, 68.3, 327.8, 0.1, 0, x = 1 },
        up = { { 620.5, 395.6, 620.5, 418.5 }, { 620.5, 420.9, 620.5, 443.7 } },
    },
    [251] = {
        { 572.8, 589.5, 383.4, 394.0, 0, -0.8, x = 1 },
        { 589.5, 603.5, 377.8, 397.4, -0.8, -0.8, x = 1 },
        { 603.5, 622.5, 383.4, 394.0, -0.8, 0, x = 1 },
        { 591.2, 601.5, 397.4, 422.0, -0.8, -1.6 },
        { 583.4, 608.5, 422.0, 434.0, -1.6, -1.6, x = 1 },
        { 566.1, 583.4, 422.0, 434.0, -2.4, -1.6, x = 1 },
        { 608.5, 620.5, 422.0, 434.0, -1.6, -2.4, x = 1 },
    },
    [250] = {
        { 569.7, 585.3, 341.8, 356.9, 0, 1, x = 1 },
        { 585.3, 603.2, 341.8, 356.9, 1, 1, x = 1 },
        { 603.2, 621.9, 341.8, 356.9, 1, 0, x = 1 },
        { 565.5, 589.8, 422.5, 436.5, 0, 1, x = 1 },
        { 589.8, 603.2, 422.5, 436.5, 1, 1, x = 1 },
        { 603.2, 624.7, 422.5, 436.5, 1, 0, x = 1 },
    },
    [1002295] = {
        { -999, 9999, 206.2, 9999, -1, -1 },
        { 365.9, 375.0, 209.8, 220.0, 0, -1 },
        { -999, 9999, -999, 141.4, 1.3, 1.3 },
        { 349.2, 390.9, 141.1, 154.3, 1.3, 0 },
        { 310.8, 317.8, 84.5, 104.4, 2.3, 2.3 },
        { 317.2, 324.3, 86.8, 99.1, 2.3, 1.3, x = 1 },
        { 293.2, 310.8, 84.5, 108.2, 2.3, 2.3 },
        { 294.6, 311.4, 108.2, 125.0, 2.3, 3.5 },
        { 294.6, 311.4, 124.7, 149.6, 3.5, 3.5 },
        up = { { 370.3, 219.4, 370.3, 212.1 }, { 370.3, 152.5, 370.3, 143.1 }, { 324.0, 92.4, 317.8, 92.4 }, { 303.1, 109.1, 303.1, 116.7 }, { 303.1, 116.7, 303.1, 124.4 } },
    },
    [1002296] = {
        { 289.7, 9999, 224.7, 283.4, -1.1, -1.1 },
    },
    [1002297] = {
        { 293.0, 313.9, 218.8, 240.2, -2, -2 },
        { 352.0, 373.3, 218.8, 240.2, -2, -2 },
        { 294.4, 313.0, 201.6, 219.3, 0, -2 },
        { 353.4, 372.4, 201.6, 219.3, 0, -2 },
        up = { { 362.7, 218.4, 362.7, 205.4 } },
    },
    [236] = {
        { -999, 512.1, -999, 9999, 1.2, 1.2 },
        { 439.2, 530.8, 305.5, 407.2, 0, 0 },
        { 465.9, 501.3, 187.1, 331.4, 1.2, 1.2 },
        { 465.9, 501.3, 384.8, 526.3, 1.2, 1.2 },
        { 257.3, 459.4, 228.9, 485.9, -1.6, -1.6 },
        { 374.9, 444.2, 319.9, 394.2, -1.6, 0, x = 1 },
        { 212.6, 233.5, 107.7, 151.7, 1.2, 0.4, x = 1 },
        up = { { 232.0, 130.1, 214.7, 130.1 } },
    },
    [237] = {
        { -999, 401.2, 66.7, 104.4, 1.6, 1.6 },
        { 391.9, 485.8, 66.7, 104.4, 1.6, 0, x = 1 },
        up = { { 482.4, 84.7, 441.8, 84.7 }, { 438.9, 84.7, 398.3, 84.7 } },
    },
    [235] = {      -- 첫 계단 = 왼쪽 아래 방 (남 → 북) · 둘째 = 오른쪽 길 (북 → 남) · 2026-12-30 게임 화면으로 확인
        { -999, 290.7, 350.4, 370.1, 2.2, 2.2 },
        { -999, 255.8, 370.1, 373.7, 2.2, 2.2 },
        { -999, 253.0, 373.7, 377.3, 2.2, 2.2 },
        { -999, 250.2, 377.3, 380.9, 2.2, 2.2 },
        { -999, 247.3, 380.9, 384.5, 2.2, 2.2 },
        { -999, 244.5, 384.5, 388.1, 2.2, 2.2 },
        { -999, 242.1, 388.1, 391.7, 2.2, 2.2 },
        { -999, 240.1, 391.7, 398.5, 2.2, 2.2 },
        { 226.7, 240.6, 398.5, 407.9, 2.2, 2.2 },
        { 229.4, 238.8, 407.9, 443.4, 2.2, 0 },
        { 257.6, 273.3, 354.9, 371.0, 2.2, 3.2, x = 1 },
        { 273.3, 290.7, 353.1, 367.0, 3.2, 3.2 },
        { 273.3, 290.7, 367.0, 399.8, 3.2, 4.8 },
        { 273.3, 290.7, 399.8, 407.9, 4.8, 4.8 },
        { 275.9, 291.6, 407.9, 444.7, 4.8, 4.8 },
        { 290.7, 329.2, 327.9, 444.7, 4.8, 4.8 },
        { -999, 9999, -999, 328, 4.8, 4.8 },
        up = { { 233.5, 441, 233.5, 425 }, { 233.6, 422, 233.9, 407 }, { 275.9, 372, 276.7, 384.5 }, { 276.8, 387, 277.7, 399.5 } },
    },
}
local function HillAt(floor, x, y)
    local z = 0
    for _, r in ipairs(HILL[floor] or {}) do
        if x >= r[1] and x < r[2] and y >= r[3] and y < r[4] then z = r[5] + (r[6] - r[5]) * (r.x and (x - r[1]) / (r[2] - r[1]) or (y - r[3]) / (r[4] - r[3])) end
    end
    return z
end
local probe_, known = nil, {}
local function ModelOf(floor)
    local m = MODEL[floor]
    if not m or DB().doverModel == false then return end
    if known[floor] == nil then          -- 새 그림은 게임을 껐다 켜야 보여요: 못 읽으면 예전 그림으로
        probe_ = probe_ or UIParent:CreateTexture(nil, "BACKGROUND")
        probe_:Hide()
        known[floor] = probe_:SetTexture(MEDIA .. m.top[1]) ~= false and probe_:SetTexture(MEDIA .. (m.big or m.stack)[1]) ~= false
    end
    return known[floor] and m or nil
end
local function ModelStack(v, floor, g, mw, mh)
    local W, H = v:GetSize()
    local k = math.min((W - mw) / g[2], (H - mh) / g[3])
    local st = { P = {}, no = { [floor] = 1 }, rank = { [floor] = 1 }, n = 1, solo = true, { y = 0 } }
    local function Q(x, y) return (x - g[2] / 2) * k, (g[3] / 2 - y) * k end
    local up = HILL[floor] and g[10]
    st.P[floor] = function(x, y) return Q(g[4] * x + g[5] * y + g[6], g[7] * x + g[8] * y + g[9] - (up and HillAt(floor, x, y) * up or 0)) end
    st.up = up and HILL[floor].up
    st.pic = { { MEDIA .. g[1], 0, 0, g[2], g[3], 0, 0, 0, 1, 1, 0, 1, 1, 0 } }; st.picP = Q
    return st
end
local function StackOf(v, key, plan, floor)
    if DB().doverModel == false or shot then return end
    local fl = byKey[key].floors
    local n = #fl
    local md = n == 1 and ModelOf(fl[1])
    if md and md.big then return ModelStack(v, fl[1], md.big, 60, 10) end
    -- 층마다 넓어서 쌓으면 서로 가리는 던전: 지금 층만 크게 (다른 층은 단축키 · 다음층)
    if ONEFLOOR[key] and floor then
        local m = ModelOf(floor)
        if m and m.stack then return ModelStack(v, floor, m.stack, 90, 20) end
    end
    -- 층마다 모형 그림이 있으면 그걸 쌓아요 (모두 같은 각도로 렌더링: 왼쪽 0.36 · 기울기 0.6)
    local pics = n > 1
    for _, f in ipairs(fl) do local m = ModelOf(f); if not (m and m.stack) then pics = false end end
    for _, f in ipairs(fl) do if not ToWorld(f, 0, 0) then return end end
    local yaw, tilt = -0.36, pics and 0.6 or n > 1 and 0.5 or 0.72
    local c, s = math.cos(yaw), math.sin(yaw)
    -- 세계 (북, 서) → 눕힌 판 (오른쪽, 위)
    local function Lay(x, y) local e = -y; return e * c + x * s, (x * c - e * s) * tilt end
    local lox, hix, loy, hiy, own = 1e9, -1e9, {}, {}, 0
    local function Grow(i, f, u, w)
        local X, Y = Lay(ToWorld(f, u, w))
        lox, hix = math.min(lox, X), math.max(hix, X); loy[i], hiy[i] = math.min(loy[i], Y), math.max(hiy[i], Y)
    end
    for i, f in ipairs(fl) do
        loy[i], hiy[i] = 1e9, -1e9
        for _, p in ipairs(plan.route.main) do if p[1] == f then for j = 1, #p[4] - 1, 2 do Grow(i, f, p[4][j], p[4][j + 1]) end end end
        for _, p in ipairs(plan.route.side or {}) do if p[1] == f then for j = 1, #p[3] - 1, 2 do Grow(i, f, p[3][j], p[3][j + 1]) end end end
        for _, st in ipairs(plan.route.stops) do if st[2] == f then Grow(i, f, st[3], st[4]) end end
        if pics then          -- 그림 네 귀퉁이까지
            local g = ModelOf(f).stack
            local x0, y0 = Lay(ToWorld(f, 0, 0))
            local q = (Lay(ToWorld(f, 1000 / MAP_W, 0)) - x0) / 1000 / g[4]
            lox, hix = math.min(lox, x0 - g[6] * q), math.max(hix, x0 + (g[2] - g[6]) * q)
            loy[i], hiy[i] = math.min(loy[i], y0 - (g[3] - g[9]) * q), math.max(hiy[i], y0 + g[9] * q)
        end
        if loy[i] > hiy[i] then local X, Y = Lay(ToWorld(f, 0.5, 0.5)); loy[i], hiy[i] = Y, Y; if lox > hix then lox, hix = X, X end end
        own = math.max(own, hiy[i] - loy[i])
    end
    local up = UPWARD[key]
    local gap = n > 1 and math.max(own * (pics and (STACKGAP[key] or 0.5) or 0.62), 45) or 0
    local z, bot, top = {}, 1e9, -1e9
    for i = 1, n do
        z[i] = STACKZ[key] and pics and -STACKZ[key][i] * own or (up and i or -i) * gap
        bot, top = math.min(bot, loy[i] + z[i]), math.max(top, hiy[i] + z[i])
    end
    local W, H = v:GetSize()
    local k = math.min((W - (n > 1 and 190 or 90)) / math.max(60, hix - lox + 50), (H - 40) / math.max(60, top - bot + 50), 3.2)
    local mx, my = (lox + hix) / 2, (bot + top) / 2
    local shift = n > 1 and -50 or 0
    local st = { P = {}, no = {}, rank = {}, c = c, s = s, tilt = tilt, k = k, n = n, right = (hix - mx) * k + shift }
    for i, f in ipairs(fl) do
        -- 지도 픽셀 → 그림판 (곱하기 · 더하기 6개)
        local function M(x, y) local X, Y = Lay(ToWorld(f, x / MAP_W, y / MAP_H)); return (X - mx) * k + shift, (Y + z[i] - my) * k end
        local ox, oy = M(0, 0); local ax, ay = M(1000, 0); local bx, by = M(0, 1000)
        ax, ay, bx, by = (ax - ox) / 1000, (ay - oy) / 1000, (bx - ox) / 1000, (by - oy) / 1000
        local gh = pics and HILL[f] and ModelOf(f).stack
        local lift = gh and gh[10] and gh[10] * ax / gh[4]          -- 계단 · 높낮이가 있는 층: 길과 번호도 같이 올려요
        st.P[f] = function(x, y) return ox + x * ax + y * bx, oy + x * ay + y * by + (lift and HillAt(f, x, y) * lift or 0) end
        st.no[f] = i; st.rank[f] = up and i or n + 1 - i          -- 아래층부터 그려요
        if pics then
            local g = ModelOf(f).stack
            local q = ax / g[4]
            st.pics = st.pics or {}
            st.pics[f] = { { { MEDIA .. g[1], 0, 0, g[2], g[3], 0, 0, 0, 1, 1, 0, 1, 1, 0 } }, function(tx, ty) return ox + (tx - g[6]) * q, oy - (ty - g[9]) * q end }
        end
        st[i] = { y = ((loy[i] + hiy[i]) / 2 + z[i] - my) * k }
    end
    return st
end

-- 공물 런: 지금 몇 번째 할 일 앞인가 (길 위 자리로 짐작 · 모르면 nil)
function ns.DungeonTribAt(key)
    local t = ns.TribOn and ns.TribOn(key)
    if not t or S.key ~= key or not S.on or not S.track or DB().doverMe == false then return end
    for i, s in ipairs(t.steps) do
        local d = Nearest(S.track, t.floor, s[1] * MAP_W, s[2] * MAP_H, 60)
        if d and d + 12 > (S.at or 0) then return i end
    end
    return #t.steps + 1
end

-- 할 일 자리까지 남은 길
function ns.DungeonStepLeft(key, st)
    local t = ns.TribOn and ns.TribOn(key)
    if not t or S.key ~= key or not S.on or not S.track or DB().doverMe == false then return end
    local d = Nearest(S.track, t.floor, st[1] * MAP_W, st[2] * MAP_H, 60)
    return d and math.max(10, math.floor(math.abs(d - (S.at or 0)) / 10 + 0.5) * 10) or nil
end
function ns.DungeonPreview() if fake and not shot then return fake.key, fake end end
function ns.GuideOn() return (fake or IsInInstance and IsInInstance()) and not shot and DB().dcard ~= false and DB().dover ~= false or false end
function ns.DungeonFloorNow(key) return S.key == key and S.floor and byKey[key] and FloorNo(key, S.floor) or nil end
function ns.DungeonFloorLine(key)
    local dg, f = byKey[key], S.key == key and S.floor
    local info = f and D.floors[f]
    if not (dg and info) then return end
    if #dg.floors < 2 then return Pick(info.ko, info.en) end
    return FloorNo(key, f) .. " / " .. #dg.floors .. "  " .. Pick(info.ko, info.en) .. (ns.DungeonUpper(key) and T(" · 위층") or "")
end
-- 서쪽 1층 지도는 높이가 둘 겹쳐 있어요: 입구 마당 · 안마당 = 아래 / 일샨나가 있는 둘레 복도 = 위 (직접 가 본 사람이 알려 줌)
function ns.DungeonUpper(key)
    if key ~= "diremaul_west" or S.key ~= key or S.floor ~= 236 or not S.track then return false end
    -- 길 전체를 쓰는 판: 2층에서 계단으로 나온 뒤 ~ 안마당으로 뛰어내리기 전 = 위층
    if S.door == "all" then
        local up, pf = false, nil
        for _, q in ipairs(S.track) do
            if q[4] > (S.at or 0) + 0.5 then break end
            if q[1] == 236 and pf == 237 then up = true
            elseif q[1] == 236 and up and math.abs(q[2] / MAP_W - 0.262) < 0.004 and math.abs(q[3] / MAP_H - 0.445) < 0.004 then up = false end
            pf = q[1]
        end
        return up
    end
    local t = S.tgt and S.tgt[6]
    if t == "Illyanna Ravenoak" then return true end
    if t ~= "Immol'thar" then return false end
    for _, q in ipairs(S.track) do if q[4] <= (S.at or 0) and q[1] ~= 236 then return false end end
    return true
end
local function Paint(v, key, plan, floor, big)
    local route = plan.route
    local ang = TurnOf(key, floor)
    local alpha = (tonumber(DB().doverAlpha) or 85) / 100
    local md = not big and ModelOf(floor)
    if not big then          -- 모형은 가로로 길면 칸도 넓게
        local w, h = 250, 290
        if md then local r = md.top[2] / md.top[3]; w = r > 1.15 and 350 or 270; h = math.min(290, math.floor(w / r + 6)) end
        if math.abs(v:GetWidth() - w) > 1 or v.mdH ~= h then v:SetSize(w, h); v.mdH = h end
    end
    if big then
        local g = not shot and #byKey[key].floors == 1 and ModelOf(floor)
        local w = g and g.big[2] / g.big[3] > 1.15 and 980 or 760
        local h = 640
        if not shot and #byKey[key].floors > 1 then          -- 여러 층: 화면이 허락하는 만큼 크게
            h = math.max(640, math.min(800, (UIParent:GetHeight() or 768) - 200)); w = math.max(w, math.floor(h * 1.15))
        end
        if math.abs(v:GetWidth() - w) > 1 or math.abs((v:GetHeight() or h) - h) > 1 then v:SetSize(w, h) end
    end
    local stack
    if big then stack = StackOf(v, key, plan, floor) elseif md then stack = ModelStack(v, floor, md.top, 4, 4) end
    local thick = DB().doverModel ~= false
    local artSig = table.concat({ key, floor, math.floor(ang * 200), alpha, v:GetWidth(), tostring(stack ~= nil), tostring(thick), tostring(shot), tostring(ns.shotLayer) }, ":")
    local keep = v.artSig == artSig
    v.artSig = artSig
    Reset(v, keep)
    local c, s = math.cos(ang), math.sin(ang)
    -- 크기: 돌린 길이 칸에 꽉 차게 (둘레 여유)
    local lox, hix, loy, hiy = 1e9, -1e9, 1e9, -1e9
    local function Grow(x, y)
        local rx, ry = x * c - y * s, x * s + y * c
        if rx < lox then lox = rx end; if rx > hix then hix = rx end
        if ry < loy then loy = ry end; if ry > hiy then hiy = ry end
    end
    for _, p in ipairs(route.main) do if p[1] == floor then for j = 1, #p[4] - 1, 2 do Grow(p[4][j] * MAP_W, p[4][j + 1] * MAP_H) end end end
    for _, st in ipairs(route.stops) do if st[2] == floor then Grow(st[3] * MAP_W, st[4] * MAP_H) end end
    if shot and big then          -- 찍기: 그림 조각이 있는 곳까지 모두
        for _, q in ipairs(ArtOf(floor) or {}) do Grow(q[2], q[3]); Grow(q[2] + q[4], q[3]); Grow(q[2], q[3] + q[5]); Grow(q[2] + q[4], q[3] + q[5]) end
    end
    if lox > hix then Grow(0, 0); Grow(MAP_W, 0); Grow(0, MAP_H); Grow(MAP_W, MAP_H) end
    local W, H = v:GetSize()
    local pad = shot and big and 6 or big and 50 or 42
    local k = math.min(W / (hix - lox + pad * 2), H / (hiy - loy + pad * 2), big and 2.2 or 0.95)
    local mx, my = (lox + hix) / 2, (loy + hiy) / 2
    local function P(x, y) return ((x * c - y * s) - mx) * k, -((x * s + y * c) - my) * k end
    v.reach = { W / 2 + (big and 260 or 0), H / 2 + (big and 200 or 0) }
    if stack then P = stack.P[floor]; v.reach = nil end
    v.stack = stack
    -- 그 층의 자리 바꾸기 (모형이면 모든 층 · 아니면 이 층만)
    local function PF(f) if stack then return stack.P[f] end return f == floor and P or nil end

    v.P, v.ang = P, ang
    v.PF = PF
    local list, isPaper = ArtOf(floor)
    local seen = {}
    for _, t in ipairs(v.names or {}) do t:Hide() end
    if stack then
        if not keep then
            for f, r in pairs(stack.rank) do
                local l, paperF = ArtOf(f)
                local pic = stack.pic or (stack.pics and stack.pics[f][1])
                if pic then l, paperF = pic, false end
                Tier(v, r)
                local cur = f == floor
                local lit = cur and 1 or stack.pics and 0.62 or 0.5
                if stack.solo and not big and MODEL[f] and MODEL[f].stack then lit = 0.8 end      -- 실내 층: 작은 지도에서 바닥이 하얗게 뜨지 않게
                local Q = stack.picP or (stack.pics and stack.pics[f][2]) or stack.P[f]
                if l and not paperF and not pic then
                    -- 두께: 아래에서 위로 갈수록 밝아지는 어두운 그림
                    for d = 5, 1, -1 do
                        local dy = d * 2.2
                        local g = (0.4 - d * 0.045) * (cur and 1 or 0.7)
                        for _, p in ipairs(l) do
                            local t = Piece(v, "s" .. r, p, function(x, y) local X, Y = Q(x, y); return X, Y - dy end, 1 - d)
                            if t then t:SetDesaturated(true); t:SetVertexColor(g * 1.05, g * 0.86, g * 0.98, 1) end
                        end
                    end
                end
                for _, p in ipairs(l or {}) do
                    local t = Piece(v, "a" .. r, p, Q, (p[14] or 0) + 1)
                    if t then t:SetDesaturated(false); t:SetVertexColor(lit, lit, lit, 1) end
                end
                v["a" .. r]:SetAlpha(paperF and 0.6 or 1)
            end
        end
    elseif list and not keep then
        if thick and not isPaper and not big then          -- 작은 지도도 살짝 두께를
            for d = 3, 1, -1 do
                for _, p in ipairs(list) do
                    local t = Piece(v, "grey", p, function(x, y) local X, Y = P(x, y); return X + d * 0.5, Y - d * 1.5 end, 1 - d)
                    if t then local g = 0.34 - d * 0.06; t:SetDesaturated(true); t:SetVertexColor(g * 1.05, g * 0.86, g * 0.98, 1) end
                end
            end
            v.grey:SetAlpha(alpha)
        end
        for _, p in ipairs(list) do
            local t = Piece(v, "art", p, P, (p[14] or 0) + 1)
            if t then t:SetVertexColor(1, 1, 1, 1); t:SetDesaturated(false) end
            seen[p[1] .. ":" .. math.floor(p[2] / 4 + 0.5) .. ":" .. math.floor(p[3] / 4 + 0.5)] = true
        end
    end
    v.art:SetAlpha(shot and 1 or alpha * (isPaper and 0.55 or (big and 0.8 or 1)))
    -- 큰 지도: 다른 층은 같은 자리에 회색으로
    if big and not stack and not keep and not shot then
        for _, of in ipairs(byKey[key].floors) do
            local ol, op = ArtOf(of)
            if of ~= floor and ol and not op and ToWorld(of, 0, 0) and ToWorld(floor, 0, 0) then
                -- 다른 층 픽셀 → 이 층 픽셀 (곱하기 · 더하기 6개)
                local function M(x, y) local wx, wy = ToWorld(of, x / MAP_W, y / MAP_H); local u, w = ToFloor(floor, wx, wy); return u * MAP_W, w * MAP_H end
                local ox, oy = M(0, 0); local ax, ay = M(1, 0); local bx, by = M(0, 1)
                ax, ay, bx, by = ax - ox, ay - oy, bx - ox, by - oy
                local function Q(x, y) return P(ox + x * ax + y * bx, oy + x * ay + y * by) end
                for _, p in ipairs(ol) do
                    local px, py = ox + p[2] * ax + p[3] * bx, oy + p[2] * ay + p[3] * by
                    if not seen[p[1] .. ":" .. math.floor(px / 4 + 0.5) .. ":" .. math.floor(py / 4 + 0.5)] then
                        local t = Piece(v, "grey", p, Q, (p[14] or 0) + 1)
                        if t then t:SetDesaturated(true); t:SetVertexColor(0.62, 0.6, 0.62, 1) end
                    end
                end
            end
        end
        v.grey:SetAlpha(alpha * 0.4)
    end

    -- 길: 지나온 길 = 가늘고 옅게 · 나중 길 = 어두운 민트 · 지금 갈 길 = 빛나는 선 (「길 선 다듬기」 2 + 4번 · 2026-12-30)
    local lw = big and 5.5 or 4
    local function Gone(x1, y1, x2, y2) Seg(v, x1, y1, x2, y2, lw * 0.42, GONE, 0.4, 1) end      -- 반투명이라 꺾이는 자리를 겹치지 않아요
    local left = 0        -- 빛 알갱이 간격을 선이 바뀌어도 이어 가요
    local gz, gs = lw * 4.4, lw * 0.8
    local function Now(x1, y1, x2, y2)
        local d = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
        if d < 0.01 then return end
        while left < d do
            Dot(v, "glow", x1 + (x2 - x1) * left / d, y1 + (y2 - y1) * left / d, gz, { 0.24, 0.92, 0.7 }, 0.24, -3)
            left = left + gs
        end
        left = left - d
        SegR(v, x1, y1, x2, y2, lw * 0.95, MINT, 1, 3)
        SegR(v, x1, y1, x2, y2, lw * 0.36, CORE, 1, 4)
    end
    for pass = 1, 2 do
        for _, lg in ipairs(plan.legs) do
            local P = PF(lg.floor)
            if P and not (lg.st == "now" and S.track) then
                for j = 1, #lg.pts - 3, 2 do
                    local x1, y1 = P(lg.pts[j] * MAP_W, lg.pts[j + 1] * MAP_H)
                    local x2, y2 = P(lg.pts[j + 2] * MAP_W, lg.pts[j + 3] * MAP_H)
                    if lg.st == "later" then
                        if pass == 1 then SegR(v, x1, y1, x2, y2, lw * 0.5 + (big and 2 or 1.5), EDGE, 0.85, -4) else SegR(v, x1, y1, x2, y2, lw * 0.5, LATER, 1, 2) end
                    elseif pass == 2 then
                        if lg.st == "now" then Now(x1, y1, x2, y2) else Gone(x1, y1, x2, y2) end
                    end
                end
            end
        end
    end

    -- 지금 갈 길: 걸어온 만큼은 옅게 · 다 잡았으면 모두 옅게
    if S.track then
        local at = not plan.tgt and math.huge or DB().doverMe ~= false and S.on and S.at or 0
        -- 길 전체를 쓰는 판이면 다음 우두머리까지만 빛나요 (지나쳤으면 되돌아갈 만큼)
        local goal = plan.tgt and S.door == "all" and plan.goal or math.huge
        local lo, hi = math.min(at, goal), math.max(at, goal)
        if at ~= math.huge and at - goal > 600 then lo, hi = goal, goal end      -- 한참 앞질러 갔으면 온 길을 다 밝히지 않아요
        for i = 1, #S.track - 1 do
            local a, b = S.track[i], S.track[i + 1]
            local P = PF(a[1])
            if P and a[1] == b[1] and b[4] > a[4] then
                local x1, y1 = P(a[2], a[3]); local x2, y2 = P(b[2], b[3])
                local function Cut(q) return math.max(0, math.min(1, (q - a[4]) / (b[4] - a[4]))) end
                local f, g = Cut(lo), Cut(hi)
                local mx, my, nx, ny = x1 + (x2 - x1) * f, y1 + (y2 - y1) * f, x1 + (x2 - x1) * g, y1 + (y2 - y1) * g
                if f > 0 then Gone(x1, y1, mx, my) end
                if g > f then Now(mx, my, nx, ny) end
                if g < 1 then
                    SegR(v, nx, ny, x2, y2, lw * 0.5 + (big and 2 or 1.5), EDGE, 0.85, -4)
                    SegR(v, nx, ny, x2, y2, lw * 0.5, LATER, 1, 2)
                end
            end
        end
    end

    -- 오르막: 올라가는 쪽을 가리키는 노란 꺾쇠 (지나간 곳 = 회색 · 쌓은 지도에선 모든 층)
    local slopes = {}
    v.ups = {}
    if stack and stack.solo then slopes[1] = stack.up and floor or nil
    elseif stack then for f in pairs(stack.P) do if HILL[f] and HILL[f].up and ModelOf(f) and ModelOf(f).stack and ModelOf(f).stack[10] then slopes[#slopes + 1] = f end end end
    for _, sf in ipairs(slopes) do
        local P = stack.P[sf]
        for _, q in ipairs(HILL[sf].up) do
            local x1, y1 = P(q[1], q[2]); local x2, y2 = P(q[3], q[4])
            local d = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
            if d > 0 then
                local ux, uy, cx, cy, z = (x2 - x1) / d, (y2 - y1) / d, (x1 + x2) / 2, (y1 + y2) / 2, big and (stack.solo and 7.5 or 5) or 3.6
                v.ups[#v.ups + 1] = { cx, cy, sf, (q[1] + q[3]) / 2, (q[2] + q[4]) / 2 }
                local gone = not plan.tgt
                if stack.solo then for i, b in ipairs(plan.bosses) do if b[2] == sf and HillAt(sf, b[3] * MAP_W, b[4] * MAP_H) >= HillAt(sf, q[3], q[4]) + 0.5 and DX.StopDone(plan.run, b) then gone = true end end end
                local at = S.track and S.on and Nearest(S.track, sf, (q[1] + q[3]) / 2, (q[2] + q[4]) / 2, 12)
                if at and at < (S.at or 0) then gone = true end
                local col = YEL          -- 지나간 계단의 꺾쇠는 안 그려요 (누르는 자리는 그대로)
                for pass = gone and 3 or 1, 2 do for e = -1, 1, 2 do
                    local bx, by = cx - ux * z * 0.6 - uy * z * e, cy - uy * z * 0.6 + ux * z * e
                    Seg(v, bx, by, cx + ux * z * 0.6, cy + uy * z * 0.6, (big and (stack.solo and 3.5 or 2.6) or 2) + (pass == 1 and (big and 3 or 2) or 0), pass == 1 and { 0.1, 0.06, 0.02 } or col, 1, pass == 1 and 5 or 6)
                end end
            end
        end
    end

    -- 계단: 길이 다른 층으로 넘어가는 곳
    local font, fs = FontOf(), (big and 14 or 12)
    local named = false
    v.flow = {}; v.stairLb = nil
    if stack and not stack.solo then
        -- 층을 잇는 점선: 지금 갈 계단은 노란색 (빛 알갱이가 흘러요)
        for i = 1, #plan.legs - 1 do
            local a, b = plan.legs[i], plan.legs[i + 1]
            if a.floor ~= b.floor and #a.pts >= 2 and #b.pts >= 2 then
                local hot = b.st == "now"
                if S.on and plan == S.plan and a.ends then hot = b.ends ~= nil and a.ends >= (S.at or 0) - 5 end
                local x1, y1 = stack.P[a.floor](a.pts[#a.pts - 1] * MAP_W, a.pts[#a.pts] * MAP_H)
                local x2, y2 = stack.P[b.floor](b.pts[1] * MAP_W, b.pts[2] * MAP_H)
                local n = math.max(2, math.floor(math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) / 11))
                for q = 0, n - 1 do
                    local f, g = (q + 0.2) / n, (q + 0.72) / n
                    Seg(v, x1 + (x2 - x1) * f, y1 + (y2 - y1) * f, x1 + (x2 - x1) * g, y1 + (y2 - y1) * g, hot and 3.5 or 1.8, hot and YEL or { 0.62, 0.53, 0.34 }, hot and 1 or 0.75, hot and 5 or 4)
                end
                if hot then v.flow[#v.flow + 1] = { x1, y1, x2, y2 } end
            end
        end
        -- 층 이름 (오른쪽)
        if stack.n > 1 then
            v.names = v.names or {}
            for f, i in pairs(stack.no) do
                local t = v.names[i]
                if not t then t = v.pins:CreateFontString(nil, "OVERLAY"); v.names[i] = t end
                local info, cur = D.floors[f], f == floor
                t:SetFont(font, cur and 17 or 13, "OUTLINE"); t:SetText(i .. "  " .. Pick(info.ko, info.en))
                if cur then t:SetTextColor(YEL[1], YEL[2], YEL[3]) else t:SetTextColor(0.75, 0.7, 0.7) end
                t:ClearAllPoints(); t:SetPoint("LEFT", v.pins, "CENTER", math.min(W / 2 - 130, (stack.right or 1e9) + 22), stack[i].y); t:Show()
            end
        end
    end
    -- 계단 · 문: 이어진 두 끝에 같은 글자 (A · B …) · 큰 지도엔 몇 층 어디로 가는지도 (「계단 구분하기」 4번 · 2026-12-30)
    --   여러 층을 쌓은 큰 지도: 점선 양쪽 끝에 같은 그림 (2026-12-31)
    local multi = stack and not stack.solo
    local gates = ns.DungeonGates(plan)
    local ends = {}
    for _, g in ipairs(gates) do
        for side = 1, 2 do
            local e, o = g[side], g[3 - side]
            local P = multi and PF(e[1]) or e[1] == floor and P
            if P then
                local x, y = P(e[2] * MAP_W, e[3] * MAP_H)
                ends[#ends + 1] = { x = x, y = y, r = big and 11 or 8, e = e, o = o, g = g, side = side }
            end
        end
    end
    ns.SpreadPins(ends)
    local taken = {}
    for _, q in ipairs(ends) do taken[#taken + 1] = { q.x - 12, q.y - 12, q.x + 12, q.y + 12 } end
    if big then for _, b in ipairs(plan.bosses) do local P = PF(b[2]); if P and (multi or b[2] == floor) then local x, y = P(b[3] * MAP_W, b[4] * MAP_H); taken[#taken + 1] = { x - 16, y - 16, x + 16, y + 16 } end end end
    for _, q in ipairs(ends) do
        local f = StairOf(v)
        local e, o, g = q.e, q.o, q.g
        local now = g.now == q.side
        local z, x, y = big and (multi and 19 or 22) or 16, q.x, q.y
        local col = now and YEL or { 0.47, 0.78, 1 }
        f:SetSize(z, z); f:ClearAllPoints(); f:SetPoint("CENTER", v.pins, "CENTER", x, y)
        f.rim:SetColorTexture(col[1], col[2], col[3], 1)
        local k = (z - 7) / 3
        local door = ns.IsDungeonDoor(e[1], e[2], e[3])
        for n = 1, 3 do
            f.st[n]:SetColorTexture(col[1], col[2], col[3], 1); f.st[n]:SetSize(k, k * n)
            f.st[n]:ClearAllPoints(); f.st[n]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 3.5 + (n - 1) * k, 3.5)
            f.st[n]:SetShown(not door and not g.no)
        end
        f.door:SetVertexColor(col[1], col[2], col[3], 1); f.door:SetShown(door and not g.no)
        f.no:SetFont(NUM, big and 16 or 12, ""); f.no:SetText(g.no or ""); f.no:SetShown(g.no ~= nil)
        f.fs:SetFont(font, big and 13 or fs, "OUTLINE"); f.fs:SetText(""); f.fs:Show(); f.fs:ClearAllPoints()
        if big then
            f.fs:SetText(multi and "" or ns.GateName(plan.key, o, door)); f.fs:SetTextColor(col[1], col[2], col[3])
            -- 오른쪽 · 왼쪽 · 위 · 아래 중에서 번호와 안 겹치는 자리
            local w, best, bn = (f.fs:GetStringWidth() or 80) + 4, nil, nil
            for i, c in ipairs({ { x + 14, y - 8, x + 14 + w, y + 8, "LEFT", "RIGHT", 4, 0 }, { x - 14 - w, y - 8, x - 14, y + 8, "RIGHT", "LEFT", -4, 0 },
                { x - w / 2, y + 12, x + w / 2, y + 28, "BOTTOM", "TOP", 0, 3 }, { x - w / 2, y - 28, x + w / 2, y - 12, "TOP", "BOTTOM", 0, -3 } }) do
                local n = i * 0.1
                for _, t in ipairs(taken) do if c[1] < t[3] and c[3] > t[1] and c[2] < t[4] and c[4] > t[2] then n = n + 1 end end
                if not bn or n < bn then best, bn = c, n end
            end
            f.fs:SetPoint(best[5], f, best[6], best[7], best[8]); taken[#taken + 1] = best
        elseif now and not named then
            named = true
            local info = D.floors[o[1]]
            f.fs:SetText(Toward(info.ko, info.en, door)); f.fs:SetTextColor(MINT[1], MINT[2], MINT[3])
            if y > H / 2 - 40 then f.fs:SetPoint("TOP", f, "BOTTOM", 0, -3) else f.fs:SetPoint("BOTTOM", f, "TOP", 0, 3) end
            v.stairLb = { f.fs, x, y, y > H / 2 - 40 }
        end
    end

    for _, s in ipairs(not shot and ns.DungeonSpots[plan.key] or {}) do
        local P = (big or s[1] == floor) and PF(s[1])
        -- 길에 이미 A · B 로 나온 계단이면 점은 빼요
        for _, g in ipairs(P and plan.gates or {}) do for j = 1, 2 do local e = g[j]; if e and e[1] == s[1] and math.abs(e[2] - s[2]) + math.abs(e[3] - s[3]) < 0.03 then P = nil end end end
        if P then
            local f = PinOf(v)
            local x, y = P(s[2] * MAP_W, s[3] * MAP_H)
            local c = s.door and { 0.47, 0.78, 1 } or { 0.86, 0.84, 0.82 }
            local z = big and 9 or 7
            f:SetSize(z, z); f:ClearAllPoints(); f:SetPoint("CENTER", v.pins, "CENTER", x, y)
            f.rim:SetVertexColor(0.1, 0.08, 0.08, 1); f.bg:SetVertexColor(c[1], c[2], c[3], 1)
            f.fs:SetFont(font, 10, ""); f.fs:SetText("")
            f.name:SetFont(font, fs, "OUTLINE"); f.name:SetText(big and Pick(s[4], s[5]) or ""); f.name:SetTextColor(c[1], c[2], c[3])
            f.name:ClearAllPoints(); if s.below then f.name:SetPoint("TOP", f, "BOTTOM", 0, -1) else f.name:SetPoint("LEFT", f, "RIGHT", 4, 0) end
        end
    end

    -- 우두머리 번호 · 같은 방 우두머리는 번호가 겹쳐서, 닿지 않을 만큼만 서로 밀어요 (북쪽 6 · 7)
    local spots = {}
    for i, b in ipairs(plan.bosses) do
        local P = PF(b[2])
        if P then
            local done, nxt, trib = DX.StopDone(plan.run, b), i == plan.ni, ns.TribOn and ns.TribOn(plan.key)
            local off = DX.Skipped(plan.key, b) and not done
            local z = (big and stack and (b[2] == floor and 27 or 21) or big and 30 or 21) * (nxt and 1.15 or done and 0.85 or off and 0.62 or 1)
            local x, y = P(b[3] * MAP_W, b[4] * MAP_H)
            if trib and off and big then z = 21 end
            if not (trib and off) or trib.pin[b[6]] then spots[#spots + 1] = { i = i, x = x, y = y, r = z / 2, z = z } end
        end
    end
    ns.SpreadPins(spots)
    local spot = {}
    for _, q in ipairs(spots) do spot[q.i] = q end
    for i, b in ipairs(plan.bosses) do
        local P = PF(b[2])
        if P then
            local here = b[2] == floor
            local done, nxt = DX.StopDone(plan.run, b), i == plan.ni
            local f = PinOf(v)
            local off = DX.Skipped(plan.key, b) and not done
            local trib = ns.TribOn and ns.TribOn(plan.key)
            local live = trib and off          -- 공물 런: 살려 둘 우두머리
            local z = (big and stack and (here and 27 or 21) or big and 30 or 21) * (nxt and 1.15 or done and 0.85 or off and 0.62 or 1)
            local x, y = P(b[3] * MAP_W, b[4] * MAP_H)
            if spot[i] then x, y = spot[i].x, spot[i].y end
            f:SetSize(z, z); f:ClearAllPoints(); f:SetPoint("CENTER", v.pins, "CENTER", x, y)
            f:SetFrameLevel(v.pins:GetFrameLevel() + (nxt and 4 or done and 1 or 2))
            local col = (done or off) and { 0.5, 0.46, 0.45 } or nxt and YEL or ACC
            f.rim:SetVertexColor(col[1], col[2], col[3], 1)
            if done or off then f.bg:SetVertexColor(0.2, 0.17, 0.18, 1) elseif nxt then f.bg:SetVertexColor(0.43, 0.31, 0.04, 1) else f.bg:SetVertexColor(0.35, 0.12, 0.18, 1) end
            f.fs:SetFont(done and font or NUM, z * 0.6, ""); f.fs:SetText(done and "×" or ns.WayNo(plan.key, plan.bosses, i))
            f.fs:SetTextColor(1, done and 0.4 or 1, done and 0.4 or 1)
            f.name:SetFont(font, fs, "OUTLINE"); f.name:SetText("")
            if off then f.fs:SetTextColor(0.62, 0.58, 0.58) end
            if trib and b[6] == trib.last and not done then f.fs:SetText(tostring(#trib.steps + 1)) end
            if live then
                f:SetShown(trib.pin[b[6]] and true or false)
                f.rim:SetVertexColor(0.43, 0.88, 0.75, 1); f.bg:SetVertexColor(0.07, 0.23, 0.2, 1); f.fs:SetText("Z"); f.fs:SetTextColor(1, 1, 1)
                if big then
                    f:SetSize(21, 21); f.fs:SetFont(NUM, 12, "")
                    f.name:SetText(Pick(b[5], b[6]) .. " · " .. T("살리기")); f.name:SetTextColor(0.43, 0.88, 0.75)
                    f.name:ClearAllPoints()
                    if b[6] == "Cho'Rush the Observer" then f.name:SetPoint("LEFT", f, "RIGHT", 5, 0) else f.name:SetPoint("BOTTOM", f, "TOP", 0, 2) end
                end
            end
            if big and not done and not off and (nxt or here and not (stack and stack.n > 1)) then
                f.name:SetText(Pick(b[5], b[6])); f.name:SetTextColor(nxt and YEL[1] or 0.92, nxt and YEL[2] or 0.87, nxt and YEL[3] or 0.86)
                f.name:ClearAllPoints()
                -- 옆 우두머리와 이름이 겹치면: 위에 있는 쪽은 위로 · 아래에 있는 쪽은 아래로
                local side, near = x > 0 and 1 or -1, 0
                for j, o in ipairs(plan.bosses) do
                    if j ~= i and o[2] == b[2] then
                        local ox, oy = P(o[3] * MAP_W, o[4] * MAP_H)
                        if math.abs(oy - y) < 34 and math.abs(ox - x) < 230 then near = (math.abs(oy - y) > 3 and y > oy or math.abs(oy - y) <= 3 and i % 2 == 0) and 2 or 1 end
                    end
                end
                if near == 1 then f.name:SetPoint("TOP", f, "BOTTOM", 0, -2)
                elseif near == 2 then f.name:SetPoint("BOTTOM", f, "TOP", 0, 2)
                elseif side > 0 then f.name:SetPoint("LEFT", f, "RIGHT", 5, 0) else f.name:SetPoint("RIGHT", f, "LEFT", -5, 0) end
            end
        end
    end
    -- 공물 런: 할 일 번호
    local trib = ns.TribOn and ns.TribOn(key)
    if trib and PF(trib.floor) and plan.tgt then
        local cur = ns.DungeonTribAt(key)
        for i, s in ipairs(trib.steps) do
            local f = PinOf(v)
            local x, y = PF(trib.floor)(s[1] * MAP_W, s[2] * MAP_H)
            local past, now = cur and i < cur, cur == i
            local z = (big and 25 or 15) * (now and 1.15 or past and 0.85 or 1)
            f:SetSize(z, z); f:ClearAllPoints(); f:SetPoint("CENTER", v.pins, "CENTER", x, y); f:SetFrameLevel(v.pins:GetFrameLevel() + (now and 5 or 3))
            if past then f.rim:SetVertexColor(0.5, 0.46, 0.45, 1); f.bg:SetVertexColor(0.2, 0.17, 0.18, 1) else f.rim:SetVertexColor(YEL[1], YEL[2], YEL[3], 1); f.bg:SetVertexColor(0.43, 0.31, 0.04, 1) end
            f.fs:SetFont(NUM, z * 0.62, ""); f.fs:SetText(tostring(i)); f.fs:SetTextColor(1, 1, 1)
            f.name:SetFont(font, fs, "OUTLINE"); f.name:SetText("")
            if big and not past then
                f.name:SetText(Pick(s[3], s[4])); f.name:SetTextColor(YEL[1], YEL[2], YEL[3]); f.name:ClearAllPoints()
                if i <= 2 then f.name:SetPoint("TOP", f, "BOTTOM", 0, -2) elseif i == 4 then f.name:SetPoint("LEFT", f, "RIGHT", 4, 8) else f.name:SetPoint("RIGHT", f, "LEFT", -5, 0) end
            end
        end
    end
    -- 들어온 자리 (첫 층)
    v.entry = nil
    do
        local p = route.main[1]
        local P = p and PF(p[1])
        if P then
            local f = PinOf(v)
            local x, y = P(p[4][1] * MAP_W, p[4][2] * MAP_H)
            f:SetSize(9, 9); f:ClearAllPoints(); f:SetPoint("CENTER", v.pins, "CENTER", x, y)
            f.rim:SetVertexColor(0.1, 0.08, 0.08, 1); f.bg:SetVertexColor(1, 1, 1, 1)
            f.fs:SetFont(font, 10, ""); f.fs:SetText("")
            f.name:SetFont(font, fs, "OUTLINE"); f.name:SetText(T("입구")); f.name:SetTextColor(1, 1, 1)
            v.entry = { f, x, y }
            f.name:ClearAllPoints()
            if not big and x > W / 2 - 34 then f.name:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 3, -2) else f.name:SetPoint("LEFT", f, "RIGHT", 4, 0) end      -- 오른쪽 끝이면 글자가 잘려서 아래로
        end
    end

    -- 아래 글
    local dg = byKey[key]
    local nx = plan.tgt and (T("다음") .. "  " .. Pick(plan.tgt[5], plan.tgt[6])) or T("다 잡았어요")
    local prog = plan.done .. " / " .. plan.want
    if plan.tgt and S.total and S.total > 0 and S.on and DB().doverMe ~= false then
        prog = (T("약 %dm")):format(math.max(10, math.floor(Left() / 10 + 0.5) * 10)) .. "  ·  " .. prog
    end
    v.cap:SetFont(font, big and 19 or 15, "OUTLINE"); v.sub:SetFont(font, big and 15 or 13, "OUTLINE")
    v.cap:SetTextColor(YEL[1], YEL[2], YEL[3]); v.sub:SetTextColor(0.93, 0.88, 0.87)
    if #dg.floors > 1 then
        local info = D.floors[floor]
        v.cap:SetText(FloorNo(key, floor) .. " / " .. #dg.floors .. "  " .. Pick(info.ko, info.en) .. (ns.DungeonUpper(key) and T(" · 위층") or ""))
        v.sub:SetText(nx .. "  ·  " .. prog)
    else
        v.cap:SetText(nx); v.sub:SetText(prog)
    end
    v.cap:ClearAllPoints(); v.cap:SetPoint("TOP", v, "BOTTOM", 0, -2)
    v.sub:ClearAllPoints(); v.sub:SetPoint("TOP", v.cap, "BOTTOM", 0, -3)
    -- 진행 카드(쐐기판)가 켜져 있으면 다음 우두머리 · 거리 · 잡은 수는 거기 있어요 → 지도 밑엔 층 이름만
    v.cap:Show(); v.sub:Show()
    if not big and ns.GuideOn() then
        local jump = plan.tgt and plan.tgt[6] == "Immol'thar" and ns.DungeonUpper(key)
        v.sub:SetText(jump and T("안마당으로 뛰어내려서 왼쪽 문으로") or "")
        if #dg.floors < 2 then v.cap:SetText("") end
        if DB().dcardFree ~= true then v.cap:Hide(); v.sub:Hide() end          -- 쐐기판이 바로 밑에 붙어 있어요
    end
    if big then
        v.memo = v.memo or v:CreateFontString(nil, "OVERLAY")
        v.memo:SetFont(font, 14, "OUTLINE"); v.memo:SetTextColor(1, 0.76, 0.84); v.memo:SetWidth(W); v.memo:SetJustifyH("CENTER")
        v.memo:SetText(plan.tgt and not shot and Pick(plan.tgt[7] or "", plan.tgt[8]) or "")
        v.memo:ClearAllPoints(); v.memo:SetPoint("TOP", v.sub, "BOTTOM", 0, -4)
    end
end

-- 내 자리: 내 직업 문장 (번호 핀과 같은 둥근 테 · 번지는 빛 없이 또렷하게 · 보는 쪽은 미니맵에 이미 있어요)
local function PaintMe(v, floor, big)
    local fl, x, y
    if S.track and S.total and S.total > 0 and S.on and DB().doverMe ~= false then fl, x, y = SpotAt(S.track, S.at) end
    if fl ~= floor or not v.P then if v.me then v.me:Hide() end return end
    local m = v.me
    if not m then
        m = CreateFrame("Frame", nil, v.pins); m:EnableMouse(false); m:SetSize(10, 10)
        local _, cls = UnitClass("player")
        local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls or ""] or { r = 1, g = 0.69, b = 0.77 }
        local function Disc(sub, r, g, bl)
            local t = m:CreateTexture(nil, "ARTWORK", nil, sub); t:SetTexture(MEDIA .. "circle", nil, nil, "TRILINEAR"); t:SetPoint("CENTER"); t:SetVertexColor(r, g, bl, 1)
            return t
        end
        m.dark, m.rim = Disc(0, 0.09, 0.05, 0.065), Disc(1, c.r, c.g, c.b)
        m.ic = Disc(2, 1, 1, 1)
        local own = { WARRIOR = 1, PALADIN = 1, HUNTER = 1, ROGUE = 1, PRIEST = 1, SHAMAN = 1, MAGE = 1, WARLOCK = 1, DRUID = 1 }
        if own[cls or ""] then m.ic:SetTexture("Interface\\AddOns\\LeelUI\\media\\cls_" .. cls:lower(), nil, nil, "TRILINEAR") end
        v.me = m
    end
    local px, py = v.P(x, y)
    m:ClearAllPoints(); m:SetPoint("CENTER", v.pins, "CENTER", px, py)
    m:SetFrameLevel(v.pins:GetFrameLevel() + 8)
    -- 내가 입구 옆이면 "입구" 글자는 잠깐 비켜요 (화살표와 겹쳐서)
    local en = v.entry
    if en then en[1].name:SetText((math.abs(en[2] - px) < 48 and math.abs(en[3] - py) < 18) and "" or T("입구")) end
    -- 계단 · 문 글자도 내 표시가 가리면 잠깐 숨겨요 (바로 옆이라 그림만으로 알아요)
    local sl = v.stairLb
    if sl then sl[1]:SetShown(not (math.abs(sl[2] - px) < 72 and math.abs(sl[3] + (sl[4] and -18 or 18) - py) < 20)) end
    local z, r, d = 28, 3.6, 6.4
    if not big then z, r, d = 13, 2.4, 4.4 end      -- 작은 지도: 번호 핀보다 살짝 작게
    m.ic:SetSize(z, z); m.rim:SetSize(z + r, z + r); m.dark:SetSize(z + d, z + d)
    m:Show()
end

----------------------------------------------------------------------
-- 켜고 끄기
----------------------------------------------------------------------
local small, large
local bigOn, moving, previewKey = false, false, nil
local sig, failed

-- 자리 옮기기: Shift 를 누른 채 지도를 끌면 돼요 (작은 지도 · 큰 지도 따로 기억) · 평소엔 마우스를 막지 않아요
local dragging, PlaceSmall
local function MoveMouse()
    local on = moving or dragging or (IsShiftKeyDown and IsShiftKeyDown()) or false
    for _, v in ipairs({ small, large }) do v:EnableMouse((on or v.pick) and true or false); v.mv:SetShown(moving or dragging == v or (on and v:IsShown() and (v:IsMouseOver() or v == small and ns.DungeonCardOver and ns.DungeonCardOver())) or false) end
    -- Ctrl 을 누르고 있을 때만 휠을 받아요 (그냥 휠 = 화면 확대 그대로)
    local ctrl = IsControlKeyDown and IsControlKeyDown() and not shot and true or false
    for _, v in ipairs({ small, large }) do v:EnableMouseWheel(ctrl) end
end
function ns.DungeonBigTime(txt)          -- 큰 지도가 떠 있으면 제목 옆에 시간을 적고 true
    if not (large and large:IsShown()) or shot then return false end
    local t = large.clock
    if not t then t = large.pins:CreateFontString(nil, "OVERLAY"); t:SetFont(NUM, 20, "OUTLINE"); t:SetTextColor(1, 1, 1); t:SetPoint("LEFT", large.cap, "RIGHT", 14, 0); large.clock = t end
    t:SetText(txt)
    return true
end
function ns.DungeonMoveMouse() if small then MoveMouse() end end
function ns.DungeonMoving() return moving or dragging == small and small ~= nil or false end
local function PlaceBig()
    local p = DB().doverBigPos
    large:SetScale((tonumber(DB().doverBigScale) or 100) / 100)
    large:ClearAllPoints()
    if p then large:SetPoint("CENTER", UIParent, "CENTER", p[1], p[2]) else large:SetPoint("CENTER", UIParent, "CENTER", 0, 30) end
end
-- 지도에서 내가 있는 곳을 누르면 거기로 (게임이 던전 안 자리를 안 알려줘서 어긋날 때) · 큰 지도는 다른 층을 눌러도 돼요
function ns.DungeonGateAt(v, cx, cy)      -- 누른 자리에 있는 문 · 계단 → 그 너머 층의 첫 점, 문인지
    if not (S.track and v.PF) then return end
    local best, bd, door
    for i = 1, #S.track - 1 do
        local a, b = S.track[i], S.track[i + 1]
        local Q = a[1] ~= b[1] and v.PF(a[1])
        if Q then
            local x, y = Q(a[2], a[3])
            local d = math.sqrt((cx - x) ^ 2 + (cy - y) ^ 2) + (b[4] < (S.at or 0) - 5 and 6 or 0)
            if d <= 17 and (not bd or d < bd) then best, bd, door = b, d, ns.IsDungeonDoor(a[1], a[2] / MAP_W, a[3] / MAP_H) end
        end
        -- 길이 그 계단으로 "나오기만" 하는 자리여도 눌러서 건너편으로 갈 수 있어요
        Q = a[1] ~= b[1] and v.PF(b[1])
        if Q then
            local x, y = Q(b[2], b[3])
            local d = math.sqrt((cx - x) ^ 2 + (cy - y) ^ 2) + 8
            if d <= 25 and (not bd or d < bd) then
                -- (미리 보기에서는 늘 건너편 층으로: 나오는 쪽 계단을 누르면 그대로였던 일 · 2026-12-31)
                -- 아직 거기까지 안 온 걸로 돼 있으면: 방금 그 계단으로 나온 것 · 이미 지났으면: 건너편으로 되돌아가기
                best, bd, door = not fake and (S.at or 0) < b[4] - 2 and S.manual ~= b[1] and b or { a[1], a[2], a[3], a[4] - 4 }, d, ns.IsDungeonDoor(b[1], b[2] / MAP_W, b[3] / MAP_H) end
        end
    end
    -- 노란 화살표(계단 그림)를 눌러도: 그 계단에서 제일 가까운 층 넘는 자리로 (화살표는 계단 가운데라 길 끝과 떨어져 있어요)
    if not best then
        local u, ud
        for _, c in ipairs(v.ups or {}) do local d = math.sqrt((cx - c[1]) ^ 2 + (cy - c[2]) ^ 2); if d <= 16 and (not ud or d < ud) and not (HILL[c[3]] and HILL[c[3]].slope) then u, ud = c, d end end
        if u then
            for i = 1, #S.track - 1 do
                local a, b = S.track[i], S.track[i + 1]
                if a[1] ~= b[1] then
                    if a[1] == u[3] then
                        local d = math.sqrt((a[2] - u[4]) ^ 2 + (a[3] - u[5]) ^ 2) + (b[4] < (S.at or 0) - 5 and 20 or 0)
                        if d <= 110 and (not bd or d < bd) then best, bd, door = b, d, false end
                    end
                    if b[1] == u[3] then
                        local d = math.sqrt((b[2] - u[4]) ^ 2 + (b[3] - u[5]) ^ 2) + 8
                        if d <= 110 and (not bd or d < bd) then best, bd, door = not fake and (S.at or 0) < b[4] - 2 and S.manual ~= b[1] and b or { a[1], a[2], a[3], a[4] - 4 }, d, false end
                    end
                end
            end
        end
    end
    return best, door
end
-- 겹친 번호를 조금씩 떼어 놓기 (세 번호가 붙어 있어도 되게 여러 번 · 제자리에서 최대 16)
function ns.SpreadPins(l)
    for _, q in ipairs(l) do q.x0, q.y0 = q.x, q.y end
    for _ = 1, 12 do
        local moved
        for a = 1, #l - 1 do
            for b = a + 1, #l do
                local p, q = l[a], l[b]
                local dx, dy = q.x - p.x, q.y - p.y
                local d, need = math.sqrt(dx * dx + dy * dy), p.r + q.r + 1
                if d < need - 0.1 then
                    if d < 0.5 then dx, dy, d = 1, 0, 1 end
                    local k = (need - (d == 1 and dx == 1 and 0 or d)) / 2 / d
                    p.x, p.y, q.x, q.y = p.x - dx * k, p.y - dy * k, q.x + dx * k, q.y + dy * k
                    moved = true
                end
            end
        end
        if not moved then break end
    end
    for _, q in ipairs(l) do
        local dx, dy = q.x - q.x0, q.y - q.y0
        local d = math.sqrt(dx * dx + dy * dy)
        if d > 16 then q.x, q.y = q.x0 + dx * 16 / d, q.y0 + dy * 16 / d end
    end
end
local function PickTry(v, cx, cy)          -- 지금 길에서 누른 자리에 가장 가까운 곳: 거리, 층, 떨어진 만큼
    local best, bs, bf, bd
    for i = 1, #S.track - 1 do
        local a, b = S.track[i], S.track[i + 1]
        local Q = a[1] == b[1] and b[4] > a[4] and v.PF(a[1])
        if Q then
            local x1, y1 = Q(a[2], a[3]); local x2, y2 = Q(b[2], b[3])
            local ux, uy = x2 - x1, y2 - y1
            local f = math.max(0, math.min(1, ((cx - x1) * ux + (cy - y1) * uy) / math.max(1e-6, ux * ux + uy * uy)))
            local d = math.sqrt((cx - x1 - ux * f) ^ 2 + (cy - y1 - uy * f) ^ 2)
            local at = a[4] + (b[4] - a[4]) * f
            -- 같은 자리를 두 번 지나는 길이면 지금 어림한 자리에서 가까운 쪽
            local sc = d + math.min(600, math.abs(at - (S.at or 0))) * 0.01
            if d <= 70 and (not bs or sc < bs) then best, bs, bf, bd = at, sc, a[1], d end
        end
    end
    return best, bf, bd
end
function ns.DungeonPickAt(v, cx, cy)      -- 그림판 가운데에서 잰 자리
    if not (S.track and v.PF) then return end
    if fake then S.hold = GetTime() + 10 end          -- 미리 보기: 누른 층을 볼 동안 저절로 걷는 걸 멈춰요
    local function Go(at, fl, why, x)
        S.at, S.floor, S.manual, S.over, S.wx = at, fl, nil, 0, nil
        if ns.DungeonNote then ns.DungeonNote(why, x) end
        return at
    end
    -- 문 · 계단 그림을 누르면 거기를 지난 걸로 (다음 층 시작 자리로)
    --   방 이름으로 내 층을 아는데 다른 층 계단을 눌렀으면 = 그 층 구경: 내 자리는 그대로 두고 지도만 넘겨요 (나락에서 눌러도 바로 되돌아오던 일)
    local rm = not fake and DX.RoomHere(S.key) or nil
    local function Gate(g)
        local mine = rm and rm.floor or S.manual and SpotAt(S.track, S.at) or nil
        if mine and mine ~= g[1] then S.floor, S.manual, S.manualT = g[1], g[1], GetTime()
        elseif mine and S.manual and S.manual ~= g[1] then S.manual, S.floor = nil, g[1]
        else return Go(g[4] + 2, g[1], "gate", g[1]) end
        if ns.DungeonNote then ns.DungeonNote("peek", g[1]) end
        return S.at
    end
    local gate = ns.DungeonGateAt(v, cx, cy)
    if gate then return Gate(gate) end
    local at, fl, d = PickTry(v, cx, cy)
    -- 지금 갈 구간 밖을 눌렀어요 (이미 지난 길 · 나중 길 · 그쪽 문과 계단): 길 전체에서 다시 찾아요
    if S.plan and S.plan.key == S.key and S.door ~= "all" and S.tgt then
        local t0, tot0, at0 = S.track, S.total, S.at
        local of, ox, oy = SpotAt(t0, at0)
        S.track, S.total = Track(S.plan, "all")
        S.at = of and Nearest(S.track, of, ox, oy, 40) or 0
        gate = ns.DungeonGateAt(v, cx, cy)
        local a2, f2, d2 = PickTry(v, cx, cy)
        if gate or a2 and (not at or d > 14 and d2 < d - 6) then
            S.door = "all"; S.plan.run.door = "all"
            if gate then return Gate(gate) end
            return Go(a2, f2, "click", math.floor(a2))
        end
        S.track, S.total, S.at = t0, tot0, at0
        Track(S.plan, S.door)
    end
    if at then return Go(at, fl, "click", math.floor(at)) end
end
local function PickInit(v)
    local t, hold, tip = 0, 0, nil
    local function Here()
        local k = v.pins:GetEffectiveScale()
        local x, y = GetCursorPosition()
        local mx, my = v.pins:GetCenter()
        if x and mx then return x / k - mx, y / k - my end
    end
    local function Tip()
        local x, y = Here()
        local g, door
        if x then g, door = ns.DungeonGateAt(v, x, y) end
        local id = g and (door and "door" or "stair") or "spot"
        if not g and x then for _, c in ipairs(v.ups or {}) do if (x - c[1]) ^ 2 + (y - c[2]) ^ 2 <= 256 then id = "arrow" end end end
        if id == tip and GameTooltip:IsOwned(v) then return end
        tip = id
        GameTooltip:SetOwner(v, "ANCHOR_CURSOR")
        if g then
            local info = D.floors[g[1]]
            GameTooltip:SetText(fake and T("누르면: 다음 층 보기") or door and T("누르면: 문 지났어요") or T("누르면: 계단 지났어요"), MINT[1], MINT[2], MINT[3])
            if info then GameTooltip:AddLine(Pick(info.ko, info.en), 1, 1, 1) end
        else
            local arrow
            for _, c in ipairs(x and v.ups or {}) do if (x - c[1]) ^ 2 + (y - c[2]) ^ 2 <= 256 then arrow = true end end
            if arrow then GameTooltip:SetText(T("오르막이에요")); GameTooltip:AddLine(T("같은 층이라 눌러도 지도는 그대로예요"), 0.8, 0.75, 0.73, true)
            elseif fake and byKey[S.key] and #byKey[S.key].floors < 2 then GameTooltip:SetText(T("미리 보기 · 한 층짜리 던전")); GameTooltip:AddLine(T("노란 화살표는 오르막이에요"), 0.8, 0.75, 0.73, true)
            elseif fake then GameTooltip:SetText(T("미리 보기 · 계단을 누르면 다음 층"))
            else GameTooltip:SetText(T("내가 있는 곳을 누르세요")); GameTooltip:AddLine(T("위치가 어긋났을 때 · 누른 자리로 바로 맞춰요"), 0.8, 0.75, 0.73, true) end
            GameTooltip:AddLine(T("Ctrl + 휠 = 크기 · Shift + 끌기 = 옮기기"), 0.62, 0.57, 0.56, true)
        end
        GameTooltip:Show()
    end
    -- 마우스가 지도 위에 0.3초 머물면 누를 수 있게 (싸움 중 · 화면을 돌리는 중엔 그대로 통과)
    v:HookScript("OnUpdate", function(self, el)
        t = t + el
        if t < 0.1 then return end
        local d = t; t = 0
        local can = not shot and not InCombatLockdown() and not (IsMouselooking and IsMouselooking()) and (fake or IsInInstance and IsInInstance()) and self:IsMouseOver() and true or false
        if can == (self.pick or false) then hold = 0; if can then Tip() end return end
        hold = hold + d
        if can and hold < 0.3 then return end
        hold = 0; self.pick = can or nil; MoveMouse()
        if can then
            tip = nil; Tip()
        elseif GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    v:HookScript("OnHide", function(self) if self.pick then self.pick = nil; self:EnableMouse(false); if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end end)
    v:HookScript("OnMouseUp", function(self, btn)
        if btn ~= "LeftButton" or not self.pick or dragging or moving or (IsShiftKeyDown and IsShiftKeyDown()) then return end
        local x, y = Here()
        if x and ns.DungeonPickAt(self, x, y) then ns.DungeonOverRefresh(); GameTooltip:Hide() end
    end)
end
-- 지도 크기 (작은 지도 · 큰 지도 따로) · 커져도 제자리: 작은 지도 = 오른쪽 위 모서리 · 큰 지도 = 가운데
local function MapSize(big, v)
    local key, pos = big and "doverBigScale" or "doverScale", big and "doverBigPos" or "doverPos"
    local old = tonumber(DB()[key]) or 100
    v = math.max(big and 50 or 60, math.min(big and 150 or 200, math.floor(v / 5 + 0.5) * 5))
    local p = DB()[pos]
    if p and v ~= old then local n = #p; p[n - 1], p[n] = p[n - 1] * old / v, p[n] * old / v end      -- 자리는 그 창의 자로 적혀 있어서 같이 바꿔요
    DB()[key] = v ~= 100 and v or nil
    if not small then return v end
    if big then if not shot and dragging ~= large then PlaceBig() end else PlaceSmall(); if ns.DungeonCardPaint then pcall(ns.DungeonCardPaint) end end
    return v
end
function _G.LeelMap_OverSize(big, v) return MapSize(big, tonumber(v) or 100) end
local function SizeInit(v)
    local f = CreateFrame("Frame", nil, v); f:EnableMouse(false); f:SetAllPoints(); f:SetFrameLevel(v:GetFrameLevel() + 60); f:Hide()
    f.fs = f:CreateFontString(nil, "OVERLAY"); f.fs:SetFont(NUM, 26, "OUTLINE"); f.fs:SetTextColor(YEL[1], YEL[2], YEL[3])
    if v == small then f.fs:SetPoint("BOTTOMLEFT", 6, 6) else f.fs:SetPoint("BOTTOMRIGHT", -10, 10) end
    local t = 0
    f:SetScript("OnUpdate", function(self, el) t = t - el; self:SetAlpha(math.max(0, math.min(1, t / 0.4))); if t <= 0 then self:Hide() end end)
    v:SetScript("OnMouseWheel", function(self, d)
        if not (IsControlKeyDown and IsControlKeyDown()) or shot or dragging then return end
        local big = self == large
        local n = MapSize(big, (tonumber(DB()[big and "doverBigScale" or "doverScale"]) or 100) + (d > 0 and 5 or -5))
        f.fs:SetText(n .. "%"); t = 1.6; f:SetAlpha(1); f:Show()
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    v:EnableMouseWheel(false)
end
local function MoveInit(v)
    v.mv = v.mv or v:CreateTexture(nil, "BACKGROUND"); v.mv:SetAllPoints(); v.mv:SetColorTexture(1, 0.69, 0.77, 0.22); v.mv:Hide()
    v:RegisterForDrag("LeftButton")
    v:SetScript("OnEnter", MoveMouse); v:SetScript("OnLeave", MoveMouse)
    v:SetScript("OnDragStart", function(self) if moving or IsShiftKeyDown() then dragging = self; self:StartMoving(); MoveMouse() end end)
    local function Stop(self)
        if dragging ~= self then return end
        self:StopMovingOrSizing(); dragging = nil
        -- 크기가 층마다 달라서: 작은 지도 = 오른쪽 위 모서리 · 큰 지도 = 가운데로 기억해요
        local k = UIParent:GetEffectiveScale() / self:GetEffectiveScale()
        if self == small then
            local r, t, ur, ut = self:GetRight(), self:GetTop(), UIParent:GetRight(), UIParent:GetTop()
            if r and t and ur and ut then DB().doverPos = { "TOPRIGHT", "TOPRIGHT", r - ur * k, t - ut * k } end
            PlaceSmall()
        else
            local x, y = self:GetCenter(); local ux, uy = UIParent:GetCenter()
            if x and ux then DB().doverBigPos = { x - ux * k, y - uy * k } end
            PlaceBig()
        end
        MoveMouse()
    end
    v:SetScript("OnDragStop", Stop); v:HookScript("OnHide", Stop)
end
function PlaceSmall()
    small:SetScale((tonumber(DB().doverScale) or 100) / 100)
    small:ClearAllPoints()
    local p = DB().doverPos
    if p then small:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    elseif Minimap then small:SetPoint("TOPRIGHT", Minimap, "TOPLEFT", -40, -24)
    else small:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -80) end
end
local function BuildViews()
    small = NewView("LeelMap_DungeonOver", 250, 290, true)
    large = NewView("LeelMap_DungeonOverBig", 760, 640, false)
    PlaceBig()
    -- 길과 번호는 모형 그림보다 늘 위에
    for _, v in ipairs({ small, large }) do v.lines:SetFrameLevel(v:GetFrameLevel() + 40); v.pins:SetFrameLevel(v:GetFrameLevel() + 46) end
    large:SetFrameStrata("HIGH")          -- 띄운 동안엔 체력바 같은 창보다 위에
    large.dots = {}
    local ft = 0
    large:SetScript("OnUpdate", function(self, el)
        ft = (ft + el * 0.55) % 1
        local n = 0
        for _, q in ipairs(self.flow or {}) do
            for j = 0, 2 do
                n = n + 1
                local t = self.dots[n]
                if not t then t = self.pins:CreateTexture(nil, "ARTWORK"); t:SetTexture(MEDIA .. "glow_soft"); t:SetBlendMode("ADD"); t:SetSize(20, 20); t:SetVertexColor(1, 0.86, 0.4, 1); self.dots[n] = t end
                local f = (ft + j / 3) % 1
                t:ClearAllPoints(); t:SetPoint("CENTER", self.pins, "CENTER", q[1] + (q[3] - q[1]) * f, q[2] + (q[4] - q[2]) * f); t:SetAlpha(math.min(1, f * 6, (1 - f) * 6)); t:Show()
            end
        end
        for i = n + 1, #self.dots do self.dots[i]:Hide() end
    end)
    -- Esc 로도 닫아요
    if type(UISpecialFrames) == "table" then UISpecialFrames[#UISpecialFrames + 1] = "LeelMap_DungeonOverBig" end
    large:SetScript("OnHide", function(self) if not self:IsShown() then bigOn = false end; if ns.DungeonCardPaint then pcall(ns.DungeonCardPaint) end end)
    MoveInit(small); MoveInit(large); PickInit(small); PickInit(large); SizeInit(small); SizeInit(large)
    local mk = CreateFrame("Frame"); pcall(mk.RegisterEvent, mk, "MODIFIER_STATE_CHANGED"); mk:SetScript("OnEvent", MoveMouse)
    PlaceSmall()
end
local function KeyNow()
    if previewKey then return previewKey end
    if not (IsInInstance and IsInInstance()) then return end
    return DX.CurrentKey()
end
local function Hide() if small then small:Hide(); large:Hide() end; sig = nil; if DB().navKept and not (IsInInstance and IsInInstance()) then HeadStop() end end
local function Refresh(el)
    local key = KeyNow()
    if not key or not ns.RouteOf(key) or not byKey[key] or (DB().dover == false and not previewKey) or (WorldMapFrame and WorldMapFrame:IsShown()) then Hide() return end
    if not small then BuildViews() end
    local plan = Plan(key)
    if not plan then Hide() return end
    S.big = bigOn
    TrackFloor(key, plan, el or 0)
    -- 이어 붙인 길의 거리표를 새로 만든 계획에도 (계단 이름이 써요)
    do
        S.plan = plan
        local a, b = S.track, S.total
        Track(plan, S.door)
        S.track, S.total = a, b
    end
    local v, o = small, large
    if bigOn then v, o = large, small end
    local ang, live = TurnOf(key, S.floor)
    local ns_ = table.concat({ plan.pick, key, S.floor, plan.done, tostring(plan.ni), tostring(bigOn), live and math.floor(ang * 40) or (DB().doverDir or "north"),
        tostring(DB().doverAlpha), tostring(DB().doverModel), tostring(shot), tostring(IsKo()), math.floor((S.at or 0) / 4), tostring(S.on), tostring(DB().doverMe), tostring(ns.GuideOn()) }, ":")
    if ns_ ~= sig or not v:IsShown() then sig = ns_; Paint(v, key, plan, S.floor, bigOn) end
    PaintMe(v, S.floor, bigOn)
    o:Hide(); v:Show()
end
function ns.DungeonSmallMap() return small end
function ns.DungeonMapDrag(on)
    if not small then return end
    if on then dragging = small; small:StartMoving(); MoveMouse() else local f = small:GetScript("OnDragStop"); if f then f(small) end end
end
ns.DungeonOverRefresh = function() sig = nil; if small then PlaceSmall(); if not shot and not dragging then PlaceBig() end end; Refresh(0) end
_G.LeelMap_DungeonOverRefresh = ns.DungeonOverRefresh
-- 모형을 만들 그림 찍기 (던전 밖에서도 돼요)
local function ShotMode(on)
    shot = on and true or false
    if not small then BuildViews() end
    if not large.shotBg then
        local t = large.grey:GetParent():CreateTexture(nil, "BACKGROUND", nil, -8)
        t:SetColorTexture(0, 0, 0, 1); t:SetAllPoints(); large.shotBg = t
        large.shotDots = {}
        for i, a in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do      -- 자 노릇을 할 네 귀퉁이 점
            local d = large:CreateTexture(nil, "OVERLAY"); d:SetColorTexture(1, 0, 1, 1); d:SetSize(6, 6); d:SetPoint(a); large.shotDots[i] = d
        end
    end
    large.shotBg:SetShown(shot)
    large:SetFrameStrata(shot and "TOOLTIP" or "HIGH")
    for _, d in ipairs(large.shotDots) do d:SetShown(shot) end
    large.lines:SetAlpha(shot and 0 or 1); large.pins:SetAlpha(shot and 0 or 1)
    large:SetScale(shot and math.max(1, ((UIParent:GetHeight() or 768) - 60) / 640) or (tonumber(DB().doverBigScale) or 100) / 100)
    large:ClearAllPoints()
    if shot then large:SetPoint("CENTER", UIParent, "CENTER", 0, 10) else PlaceBig() end
end

-- 던전 안에서만: 지도 키 (M) = 큰 지도 · Shift + M = 원래 게임 지도 (나오면 저절로 돌려줘요)
--   키를 바꾸는 건 싸움 중에 막혀 있어서, 싸움 중이면 끝난 뒤에 해요
local keyOwner, keysOn = CreateFrame("Frame"), false
local function ApplyKeys()
    local want = false
    if DB().dover ~= false and DB().doverM ~= false and IsInInstance and IsInInstance() and not failed then
        local key = DX.CurrentKey()
        want = (key and ns.RouteOf(key) and byKey[key]) and true or false
    end
    if want == keysOn or InCombatLockdown() then return end
    keysOn = want
    ClearOverrideBindings(keyOwner)
    if not want then return end
    for _, k in ipairs({ GetBindingKey("TOGGLEWORLDMAP") }) do
        if not k:find("SHIFT-", 1, true) then
            SetOverrideBinding(keyOwner, true, k, "LEELUI_DMAPBIG")
            if not k:find("-", 1, true) then SetOverrideBinding(keyOwner, true, "SHIFT-" .. k, "TOGGLEWORLDMAP") end
        end
    end
end

-- 층 보조 장치: 걸은 거리 말고 다른 신호로도 층이 바뀐 걸 알아채요
--   ① 실내 · 실외가 바뀜 + 곧 계단/문 (70야드 안) → 그 계단을 지난 걸로  ② 1초 넘게 떨어짐 + 뛰어내리는 길 → 뛰어내린 자리로
--   ③ 게임이 준 신호(실내 여부 · 구역 이름 · 몹 이름)를 층과 같이 적어 둬요 → 다음 판에 층을 배우는 자료 (DB().dsig · 최근 400줄)
do
    local JUMP = { diremaul_west = { tgt = "Immol'thar", floor = 236, u = 0.262, v = 0.445 } }
    local inAt, fallT, acc, cool, mobs, lastKey, lastFl, lastSub = nil, 0, 0, 0, {}, nil, nil, nil
    local function Txt(f) local ok, v = pcall(f); if ok and type(v) == "string" and not Secret(v) then return v end return "" end
    local function Live() return not fake and S.key and S.track and IsInInstance and IsInInstance() and true or false end
    local function Note(kind, x)
        local l = DB().dsig or {}
        DB().dsig = l
        l[#l + 1] = ("%s|%s|%s|%d|%s|%s|%s"):format(date and date("%m-%d %H:%M:%S") or time(), S.key or "", tostring(S.floor), math.floor(S.at or 0), tostring(S.tgt and S.tgt[6] or ""), kind, tostring(x or ""))
        while #l > 400 do table.remove(l, 1) end
    end
    ns.DungeonNote = function(k, x) if Live() then pcall(Note, k, x) end end
    -- 앞에 있는 다음 층 바뀌는 자리까지 거리
    local function Ahead()
        local cur = SpotAt(S.track, S.at)
        for _, q in ipairs(S.track) do if q[4] >= S.at and q[1] ~= cur then return q, q[4] - S.at end end
    end
    local function Snap(at, why)
        S.at, S.over, S.wx, S.manual = at, 0, nil, nil
        sig = nil; cool = GetTime() + (why == "fall" and 0.3 or 4)
        Note("snap", why)
    end
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "NAME_PLATE_UNIT_ADDED" }) do pcall(f.RegisterEvent, f, e) end
    f:SetScript("OnEvent", function(_, e, unit)
        if not Live() then return end
        if e == "NAME_PLATE_UNIT_ADDED" then
            local ok, n = pcall(UnitName, unit)
            local okp, pl = pcall(UnitIsPlayer, unit)
            if not ok or type(n) ~= "string" or Secret(n) or (okp and (Secret(pl) or pl)) then return end
            local k = n .. tostring(S.floor)
            if mobs[k] then return end
            mobs[k] = true; Note("mob", n)
        else Note(e, Txt(GetSubZoneText) .. "/" .. Txt(GetMinimapZoneText)) end
    end)
    f:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        if acc < 0.1 then return end
        local d = acc; acc = 0
        if not Live() then inAt, fallT = nil, 0 return end
        if lastKey ~= S.key then lastKey, mobs, inAt = S.key, {}, nil end
        if lastFl ~= S.floor then lastFl = S.floor; Note("floor", S.why) end
        local ok, v = pcall(IsIndoors)
        if ok and not Secret(v) then
            v = v and true or false
            if inAt ~= nil and v ~= inAt then
                Note(v and "in" or "out")
                local q, far = Ahead()
                if q and far <= 70 and GetTime() > cool and not S.manual then Snap(q[4] + 2, "indoor") end
            end
            inAt = v
        end
        local okf, fl = pcall(IsFalling)
        if okf and not Secret(fl) and fl then fallT = fallT + d
        else
            if fallT >= 1.3 then          -- 그냥 뛰기가 1초쯤이라 그보다 길 때만
                Note("fall", ("%.1f"):format(fallT))
                local j = JUMP[S.key]
                if j and S.tgt and S.tgt[6] == j.tgt then
                    local at = Nearest(S.track, j.floor, j.u * MAP_W, j.v * MAP_H, 30)
                    if at and S.at < at + 5 then Snap(at, "fall") end
                end
            end
            fallT = 0
        end
    end)
end

-- 진행 카드가 물어보는 남은 거리 (모르면 nil)
function ns.DungeonLeft(key)
    if S.key ~= key or not S.tgt or not S.on or not S.total or S.total <= 0 or DB().doverMe == false then return end
    if not (small and (small:IsShown() or large:IsShown())) then return end
    return math.max(10, math.floor(Left() / 10 + 0.5) * 10)
end

local fr, acc = CreateFrame("Frame"), 0
fr:SetScript("OnUpdate", function(_, el)
    acc = acc + el
    local step = ((DB().doverDir == "face") and small and (small:IsShown() or large:IsShown())) and 0.05 or 0.15
    if acc < step then return end
    local d = acc; acc = 0
    pcall(ApplyKeys)
    if failed then return end
    local ok, err = pcall(Refresh, d)
    if not ok then failed = tostring(err); Hide(); Say(T("던전 전체 지도에서 오류가 나서 껐어요") .. ": " .. failed) end
end)
fr:RegisterEvent("PLAYER_REGEN_DISABLED"); fr:RegisterEvent("PLAYER_ENTERING_WORLD")
fr:SetScript("OnEvent", function(_, e, login, reload)
    if e == "PLAYER_REGEN_DISABLED" then bigOn = false
    else
        -- 문으로 걸어 들어왔으면 입구부터 (다시 불러오기 · 접속이면 저장해 둔 자리 그대로)
        local again = DB().doverV ~= 2     -- 예전 판에서 틀리게 남은 자리는 한 번 지워요
        DB().doverV = 2
        if (again or (not login and not reload)) and DB().drun then
            DB().drun.at, DB().drun.atFor = nil, nil
            -- 우두머리를 잡은 판에 문으로 들어왔으면 = 죽고 돌아온 것 → 입구부터 다시 가는 길
            DB().drun.door = (not login and not reload and IsInInstance and IsInInstance()) and true or nil
        end
        S.doorIn = (not login and not reload) and "door" or "keep"
        S.lastRoom = nil
        S.key = nil; bigOn = false; if IsInInstance and IsInInstance() then previewKey, fake = nil, nil end end
    sig = nil
end)

local function Active() return KeyNow() and S.floor and S.key == KeyNow() end
function _G.LeelMap_OverBig()
    if DB().dover == false and not previewKey then return end
    if not KeyNow() then Say(T("던전 안에서 써요 · 미리 보기: /르엘던전지도 보기")) return end
    -- 게임 지도가 열려 있으면 (Shift + M) 그것부터 닫아요
    if WorldMapFrame and WorldMapFrame:IsShown() then
        if not InCombatLockdown() and ToggleWorldMap then ToggleWorldMap() end
        return
    end
    bigOn = not bigOn; sig = nil
    if not failed then pcall(Refresh, 0) end
    if ns.DungeonCardPaint then pcall(ns.DungeonCardPaint) end
end
function _G.LeelMap_OverFloor(step)
    if not Active() then return end
    local fl = byKey[S.key].floors
    if #fl < 2 then Say(T("이 던전은 한 층이에요")) return end
    -- 던전 안: 길에서 다음(이전)에 나오는 층으로 = 내 자리도 그 계단 끝으로 옮겨요 (층을 못 따라왔을 때 한 번만 누르면 맞아요)
    if not fake and S.track and not bigOn then
        local cur, to = SpotAt(S.track, S.at), nil
        if step > 0 then
            for _, q in ipairs(S.track) do if q[4] >= S.at and q[1] ~= cur then to = q; break end end
        else
            for k = #S.track, 1, -1 do local q = S.track[k]; if q[4] <= S.at and q[1] ~= cur then to = q; break end end
        end
        if to then
            if ns.DungeonNote then ns.DungeonNote("hand", step) end
            S.at, S.manual, S.floor, S.over, S.wx = math.max(0, to[4] + (step > 0 and 2 or -3)), nil, to[1], 0, nil
            sig = nil
            if not failed then pcall(Refresh, 0) end
            return
        end
    end
    local i = (FloorNo(S.key, S.floor) - 1 + step) % #fl + 1
    S.manual, S.floor = fl[i], fl[i]
    S.manualT = GetTime()
    sig = nil
    if not failed then pcall(Refresh, 0) end
end
function _G.LeelMap_OverMove(on)
    if on == nil then on = not moving end
    if on and not KeyNow() then _G.LeelMap_OverPreview("stratholme_ud") end
    if not small then BuildViews() end
    moving = on and true or false
    sig = nil; MoveMouse()
    Say(moving and T("분홍 칸을 끌어서 옮기세요 · 끝나면 /르엘던전지도 옮기기 · 평소엔 Shift 를 누른 채 끌어도 돼요") or T("던전 전체 지도 자리를 저장했어요"))
end
function _G.LeelMap_OverReset() DB().doverPos = nil; DB().doverBigPos = nil; DB().doverScale = nil; DB().doverBigScale = nil; if large then PlaceBig() end; ns.DungeonOverRefresh() end
-- 던전 밖에서 미리 보기 (다시 부르면 닫아요)
function _G.LeelMap_OverPreview(key)
    if previewKey and (not key or key == previewKey) then previewKey, fake, bigOn = nil, nil, false; S.key = nil; Hide(); if ns.DungeonCardPaint then ns.DungeonCardPaint() end return end
    if IsInInstance and IsInInstance() then Say(T("던전 안에선 지금 던전 지도가 바로 떠요")) return end
    key = key or "stratholme_ud"
    if not byKey[key] then return end
    previewKey, fake, bigOn, failed = key, { key = key, done = {}, kt = {}, t0 = time() }, false, nil
    S.key = nil; sig = nil
    if C_Timer and C_Timer.After and ns.DungeonCardPaint then C_Timer.After(0.3, function() pcall(ns.DungeonCardPaint) end) end
    Say((T("미리 보기: %s · 다음 우두머리 = /르엘던전지도 다음 · 크게 = /르엘던전지도 크게 · 닫기 = /르엘던전지도 보기")):format(Pick(byKey[key].ko, byKey[key].en)))
end

local function FindKey(t)
    t = t:gsub("%s+", ""):lower()
    if byKey[t] then return t end
    for _, d in ipairs(D.dungeons) do
        if (d.ko or ""):gsub("%s+", ""):lower():find(t, 1, true) or (d.en or ""):gsub("%s+", ""):lower():find(t, 1, true) then return d.key end
    end
end
-- 던전 안에서 무엇을 읽을 수 있는지 (방향 · 속도 · 미니맵 크기 · 방 이름)
local function Status()
    local function R(f, ...)
        if type(f) ~= "function" then return "없음" end
        local ok, v = pcall(f, ...)
        if not ok then return "오류" end
        if v == nil then return "안 줌" end
        if Secret(v) then return "숨김" end
        return type(v) == "number" and ("%.2f"):format(v) or tostring(v)
    end
    Say(("가는 쪽 %s"):format(Face() and ("%.0f도 (%s)"):format(math.deg(Face()) % 360, Num(GetPlayerFacing) and "게임" or "화면 표시") or "모름"))
    Say(("방 %s · 층 %s (%s) · 방향 %s · 속도 %s · 걷는 중 %s · 미니맵 반경 %s%s"):format(
        R(GetMinimapZoneText), tostring(S.floor), tostring(S.why), R(GetPlayerFacing), R(GetUnitSpeed, "player"), R(IsPlayerMoving),
        R(C_Minimap and C_Minimap.GetViewRadius), failed and (" · 오류 " .. failed) or ""))
end

----------------------------------------------------------------------
-- 위치 시험: 비행 조련사 몇 곳을 잠깐씩 길 안내로 잡고, 화면에 뜬 표시 자리 · 거리를 적어 둬요 (LeelMapDB.navTest)
--   이 숫자로 진짜 내 자리를 계산할 수 있는지 알아봐요 · 끝나면 원래 길 안내로 돌려놔요
----------------------------------------------------------------------
local probe
local function Val(f, ...)
    if type(f) ~= "function" then return "none" end
    local ok, v = pcall(f, ...)
    if not ok then return "error" end
    if Secret(v) then return "secret" end
    if v == nil then return "nil" end
    return v
end
local function ProbeStart()
    if probe then return end
    local inside = IsInInstance and IsInInstance()
    if InCombatLockdown() then Say(T("싸움이 끝난 뒤에 해 주세요")) return end
    local L = ns.DungeonLocator
    if not (C_SuperTrack and C_SuperTrack.SetSuperTrackedMapPin and C_Navigation and L and L.Note) then Say(T("이 게임 판에는 길 안내 기능이 없어요")) return end
    local saved = L.Note()
    if not saved then Say(T("길 안내 상태를 읽을 수 없어요")) return end
    local fac = UnitFactionGroup and UnitFactionGroup("player")
    local side = fac == "Alliance" and 1 or 2
    -- 이 던전 둘레 여덟 방향에서 하나씩
    local wx, wy
    if inside and S.floor then wx, wy = ToWorld(S.floor, 0.5, 0.5) else wx, wy = Num(UnitPosition, "player"), nil end
    if not inside and wx then local ok, _, b = pcall(UnitPosition, "player"); if ok and type(b) == "number" and not Secret(b) then wy = b end end
    wx, wy = wx or 0, wy or 0
    local sec = {}
    for id, nd in pairs(D.taxi) do
        if nd[2] == 3 or nd[2] == side then
            local dx, dy = nd[3] - wx, nd[4] - wy
            local s, d = math.floor((atan2(dy, dx) + math.pi) / (2 * math.pi) * 10) % 10 + 1, dx * dx + dy * dy
            if not sec[s] or d < sec[s][2] then sec[s] = { id, d } end
        end
    end
    local ids = {}
    for s = 1, 10 do if sec[s] then ids[#ids + 1] = sec[s][1] end end
    local fl, x, y
    if inside then fl, x, y = SpotAt(S.track or {}, S.at or 0) end
    local gx, gy
    if fl then gx, gy = ToWorld(fl, x / MAP_W, y / MAP_H) end
    probe = { ids = ids, i = 0, t = 0, saved = saved, rec = { v = 2, inside = inside and true or false, when = date and date("%m-%d %H:%M:%S") or time(), key = S.key, floor = S.floor, at = S.at, room = Val(GetMinimapZoneText),
        guess = { gx, gy }, facing = Val(GetPlayerFacing), speed = Val(GetUnitSpeed, "player"), moving = Val(IsPlayerMoving), radius = Val(C_Minimap and C_Minimap.GetViewRadius),
        zoom = Val(GetCameraZoom), fov = Val(GetCVar, "cameraFov"), rot = Val(GetCVar, "rotateMinimap"), scale = UIParent:GetEffectiveScale(), ui = { UIParent:GetSize() },
        wf = { WorldFrame and WorldFrame:GetSize() }, wfs = WorldFrame and WorldFrame:GetEffectiveScale(), posx = Val(UnitPosition, "player"), nodes = {} } }
    Say(T("위치 시험 중 · 12초쯤 움직이지 말고 화면도 돌리지 마세요"))
end
local function ProbeEnd(why)
    local p = probe
    probe = nil
    pcall(ns.DungeonLocator.Restore, p.saved)
    local r = p.rec
    r.why = why
    local mk, ds, inside = 0, 0, 0
    for _, n in ipairs(r.nodes) do
        if type(n.x) == "number" then mk = mk + 1; if n.clamped == false then inside = inside + 1 end end
        if type(n.dist) == "number" and n.dist > 0 then ds = ds + 1 end
    end
    local list = DB().navTest or {}
    list[#list + 1] = r
    while #list > 12 do table.remove(list, 1) end
    DB().navTest = list
    Say((T("위치 시험 끝 · %d곳 중 화면 표시 %d (화면 안 %d) · 거리 %d · 방향 %s · 걷는 중 %s")):format(#r.nodes, mk, inside, ds,
        type(r.facing) == "number" and ("%.2f"):format(r.facing) or tostring(r.facing), tostring(r.moving)))
end
local pf = CreateFrame("Frame")
pf:SetScript("OnUpdate", function(_, el)
    local p = probe
    if not p then return end
    if InCombatLockdown() then ProbeEnd("combat") return end
    p.t = p.t + el
    -- 0.1초마다 표시 자리 · 내 자리 · 방향을 모아요 (표시가 천천히 옮겨 가는지도 보여요)
    if p.i > 0 and p.t >= (p.nextS or 0) then
        p.nextS = p.t + 0.1
        local f, q = Val(C_Navigation.GetFrame), {}
        if type(f) == "table" or type(f) == "userdata" then
            local ok, x, y = pcall(f.GetCenter, f)
            if ok and type(x) == "number" and not Secret(x) then q[1], q[2] = ("%.2f"):format(x), ("%.2f"):format(y) end
        end
        local okU, ux, uy = pcall(UnitPosition, "player")
        if okU and type(ux) == "number" and not Secret(ux) then q[3], q[4] = ("%.2f"):format(ux), ("%.2f"):format(uy) end
        p.samples[#p.samples + 1] = ("%.2f:%s,%s,%s,%s,%s,%s,%s"):format(p.t, q[1] or "-", q[2] or "-", q[3] or "-", q[4] or "-", tostring(Val(GetPlayerFacing)),
            tostring(Val(C_Navigation.WasClampedToScreen)), tostring(Val(C_Navigation.GetTargetState)))
    end
    if p.i > 0 and p.t < 1.2 then return end
    if p.i > 0 then
        local n = { id = p.ids[p.i], valid = Val(C_Navigation.HasValidScreenPosition), clamped = Val(C_Navigation.WasClampedToScreen), state = Val(C_Navigation.GetTargetState), dist = Val(C_Navigation.GetDistance) }
        local okT, k, t = pcall(C_SuperTrack.GetSuperTrackedMapPin)
        n.tracked = okT and not Secret(t) and t == n.id
        local f = Val(C_Navigation.GetFrame)
        n.frame = type(f)
        if type(f) == "table" or type(f) == "userdata" then
            local ok, x, y = pcall(f.GetCenter, f)
            if not ok then n.x = "error" elseif Secret(x) then n.x = "secret" else n.x, n.y = x or "nil", y end
            local okS, sc = pcall(f.GetEffectiveScale, f)
            if okS and not Secret(sc) then n.sc = sc end
        end
        n.facing = Val(GetPlayerFacing)
        n.s = table.concat(p.samples, " ")
        p.rec.nodes[p.i] = n
    end
    p.i, p.t, p.nextS, p.samples = p.i + 1, 0, 0, {}
    if not p.ids[p.i] then ProbeEnd("ok") return end
    pcall(C_SuperTrack.SetSuperTrackedMapPin, (Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode) or 2, p.ids[p.i])
end)

-- 한 바퀴 시험 (던전 밖): 조련사 두 곳을 7초씩 잡아 두고, 제자리에서 도는 동안 표시 자리와 보는 쪽을 촘촘히 적어요 (LeelMapDB.navSpin)
local spin
local function SpinStart()
    if probe or spin then return end
    local L = ns.DungeonLocator
    local ok, ux, uy, uz = pcall(UnitPosition, "player")
    if (IsInInstance and IsInInstance()) or not ok or type(ux) ~= "number" or Secret(ux) then Say(T("던전 밖에서 해 주세요")) return end
    if InCombatLockdown() then Say(T("싸움이 끝난 뒤에 해 주세요")) return end
    local saved = C_SuperTrack and C_Navigation and L and L.Note and L.Note()
    if not saved then Say(T("길 안내 상태를 읽을 수 없어요")) return end
    -- 멀고 평평한 곳 하나 · 가깝고 높이가 다른 곳 하나
    local side = UnitFactionGroup and UnitFactionGroup("player") == "Alliance" and 1 or 2
    local far, near, fd, nd_
    for id, nd in pairs(D.taxi) do
        if nd[2] == 3 or nd[2] == side then
            local d = math.sqrt((nd[3] - ux) ^ 2 + (nd[4] - uy) ^ 2)
            if d > 2000 and (not fd or d < fd) then far, fd = id, d end
            if d > 120 and (not nd_ or d < nd_) then near, nd_ = id, d end
        end
    end
    spin = { ids = { far, near }, i = 0, t = 0, saved = saved, rec = { when = date and date("%m-%d %H:%M:%S") or time(), x = ux, y = uy, z = Val(function() return uz end), zoom = Val(GetCameraZoom), ui = { UIParent:GetSize() }, nodes = {} } }
    Say(T("한 바퀴 시험 · 지금부터 14초 동안 A 키(왼쪽 돌기)를 꾹 누르고 계세요"))
end
local sf = CreateFrame("Frame")
sf:SetScript("OnUpdate", function(_, el)
    local p = spin
    if not p then return end
    p.t = p.t + el
    if p.i > 0 and p.t < 7 then
        if p.t < 0.3 or #p.s >= 400 then return end
        local f, face = Val(C_Navigation.GetFrame), Num(GetPlayerFacing)
        if face and type(f) ~= "string" then
            local ok, x, y = pcall(f.GetCenter, f)
            if ok and type(x) == "number" and not Secret(x) then
                p.s[#p.s + 1] = ("%.4f,%.2f,%.2f,%s"):format(face, x, y, Val(C_Navigation.WasClampedToScreen) == false and "0" or "1")
            end
        end
        return
    end
    if p.i > 0 then p.rec.nodes[p.i] = { id = p.ids[p.i], dist = Val(C_Navigation.GetDistance), s = table.concat(p.s, " "), n = #p.s } end
    p.i, p.t, p.s = p.i + 1, 0, {}
    if not p.ids[p.i] then
        spin = nil
        pcall(ns.DungeonLocator.Restore, p.saved)
        local list = DB().navSpin or {}
        list[#list + 1] = p.rec
        while #list > 4 do table.remove(list, 1) end
        DB().navSpin = list
        Say((T("한 바퀴 시험 끝 · 적은 점 %d개 · 이제 손을 떼세요")):format((p.rec.nodes[1] and p.rec.nodes[1].n or 0) + (p.rec.nodes[2] and p.rec.nodes[2].n or 0)))
        return
    end
    pcall(C_SuperTrack.SetSuperTrackedMapPin, (Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode) or 2, p.ids[p.i])
end)

----------------------------------------------------------------------
-- 자리 찾기 (시험): 화면 가장자리로 밀려난 길 안내 표시로 내 자리를 거꾸로 계산해요
--   재어 보고 알아낸 규칙: 아래쪽 가장자리의 표시 = 가로로 sin(방위) · 옆 가장자리의 표시 = 세로로 cos(방위) 에 비례
--   모르는 값 = 내 자리 2 + 화면 방향 1 + 화면 기울기에 따라 바뀌는 값 4 → 조련사 여러 곳으로 한꺼번에 풀어요
----------------------------------------------------------------------
local PRIOR, LOOSE = { 1.04, 0.64, -0.21, -0.45 }, { 0.09, 0.08, 0.07, 0.15 }
-- rows = { {세계 x, y, z, 화면 x, y (가운데 0 · 화면 반 너비 = 1)}, ... } · hh = 화면 반 높이 / 반 너비
local function Residuals(rows, hh, q, out)
    for i, r in ipairs(rows) do
        local dx, dy = r[1] - q[1] * 1000, r[2] - q[2] * 1000
        local h = math.sqrt(dx * dx + dy * dy)
        local a = atan2(dy, dx) - q[3]
        local e = (r[3] + 18) / math.max(h, 50)
        local sn, cs = math.sin(a), math.cos(a)
        if r.side then
            out[i] = ((-sn >= 0) == (r[4] >= 0)) and (q[5] * cs + q[6] + q[7] * e - r[5]) * 100 or 200
        else out[i] = (-q[4] * sn / (1 + 0.45 * e) - r[4]) * 100 end
    end
    local n = #rows
    for k = 1, 4 do out[n + k] = (q[3 + k] - PRIOR[k]) / LOOSE[k] end
    return n + 4
end
local function Cost(res, n) local c = 0; for i = 1, n do c = c + 2 * (math.sqrt(1 + res[i] * res[i]) - 1) end return c end
local STEP = { 1e-3, 1e-3, 1e-4, 1e-4, 1e-4, 1e-4, 1e-4 }
local function Descend(rows, hh, q)
    local r0, r1, J = {}, {}, {}
    local n = Residuals(rows, hh, q, r0)
    local cost, lam = Cost(r0, n), 1e-2
    for _ = 1, 40 do
        for k = 1, 7 do
            local keep = q[k]; q[k] = keep + STEP[k]
            Residuals(rows, hh, q, r1); q[k] = keep
            J[k] = J[k] or {}
            for i = 1, n do J[k][i] = (r1[i] - r0[i]) / STEP[k] end
        end
        local w = {}
        for i = 1, n do w[i] = 1 / math.sqrt(1 + r0[i] * r0[i]) end
        local H, g = {}, {}
        for a = 1, 7 do
            H[a] = {}; local v = 0
            for i = 1, n do v = v + w[i] * J[a][i] * r0[i] end
            g[a] = v
            for b = 1, 7 do local z = 0; for i = 1, n do z = z + w[i] * J[a][i] * J[b][i] end; H[a][b] = z end
        end
        local better = false
        for _ = 1, 6 do
            local M = {}
            for a = 1, 7 do M[a] = {}; for b = 1, 7 do M[a][b] = H[a][b] end; M[a][a] = H[a][a] * (1 + lam) + 1e-9; M[a][8] = -g[a] end
            local ok = true
            for c = 1, 7 do
                local pv = c
                for r = c + 1, 7 do if math.abs(M[r][c]) > math.abs(M[pv][c]) then pv = r end end
                if math.abs(M[pv][c]) < 1e-14 then ok = false break end
                M[c], M[pv] = M[pv], M[c]
                for r = 1, 7 do if r ~= c then local f = M[r][c] / M[c][c]; if f ~= 0 then for k = c, 8 do M[r][k] = M[r][k] - f * M[c][k] end end end end
            end
            if ok then
                local t = {}
                for a = 1, 7 do t[a] = q[a] + M[a][8] / M[a][a] end
                Residuals(rows, hh, t, r1)
                local c1 = Cost(r1, n)
                if c1 < cost then
                    local gain = cost - c1
                    for a = 1, 7 do q[a] = t[a] end
                    for i = 1, n do r0[i] = r1[i] end
                    cost, lam, better = c1, lam * 0.3, true
                    if gain < 1e-7 then return cost end
                    break
                end
            end
            lam = lam * 8
        end
        if not better then break end
    end
    return cost
end
-- sx, sy = 어림 자리 (세계 좌표) → 찾은 x, y, 남은 어긋남, 쓴 표시 수
local function SolveSpot(raw, sx, sy, hh)
    local rows = {}
    for _, r in ipairs(raw) do
        local X, Y = r[4], r[5]
        local side = math.abs(X) > 0.984 and math.abs(Y) < 0.46
        local bottom = Y < -(hh - 0.0165) and math.abs(X) < 0.896
        if side or bottom then rows[#rows + 1] = { r[1], r[2], r[3], X, Y, side = side } end
    end
    if #rows < 6 then return nil, nil, nil, #rows end
    local best, bq
    -- 화면 방향 48가지를 먼저 훑고, 제일 그럴듯한 셋만 끝까지 풀어요 (끊김 줄이기)
    local cand, tmp = {}, {}
    for i = 0, 47 do
        local q = { sx / 1000, sy / 1000, i * math.pi / 24, PRIOR[1], PRIOR[2], PRIOR[3], PRIOR[4] }
        cand[#cand + 1] = { Cost(tmp, Residuals(rows, hh, q, tmp)), q }
    end
    table.sort(cand, function(m, n) return m[1] < n[1] end)
    local tried = {}
    for _, cd in ipairs(cand) do
        local far = true
        for _, t in ipairs(tried) do if math.abs((cd[2][3] - t + math.pi) % (2 * math.pi) - math.pi) < 0.3 then far = false end end
        if far then
            tried[#tried + 1] = cd[2][3]
            local c = Descend(rows, hh, cd[2])
            if not best or c < best then best, bq = c, cd[2] end
            if #tried >= 3 then break end
        end
    end
    return bq[1] * 1000, bq[2] * 1000, best / #rows, #rows
end
ns.SolveSpot = SolveSpot

local seek, seekNext = nil, 0
busy = function() return (seek or probe or spin) and true or false end
local function SeekStart(say)
    if seek or probe or spin or InCombatLockdown() then return end
    local L = ns.DungeonLocator
    local inside = IsInInstance and IsInInstance()
    if not (C_SuperTrack and C_SuperTrack.SetSuperTrackedMapPin and C_Navigation and L and L.Note) then return end
    local sx, sy
    if inside then
        if not (S.floor and S.track) then return end
        local fl, x, y = SpotAt(S.track, S.at)
        sx, sy = ToWorld(fl or S.floor, (x or MAP_W / 2) / MAP_W, (y or MAP_H / 2) / MAP_H)
    else
        local ok, a, b = pcall(UnitPosition, "player")
        if ok and type(a) == "number" and not Secret(a) then sx, sy = a + 150, b - 150 end   -- 밖: 일부러 어긋난 곳에서 시작해 봐요
    end
    if not sx then return end
    local saved = L.Note()
    if not saved then return end
    local side = UnitFactionGroup and UnitFactionGroup("player") == "Alliance" and 1 or 2
    local sec, ids = {}, {}
    for id, nd in pairs(D.taxi) do
        if nd[2] == 3 or nd[2] == side then
            local dx, dy = nd[3] - sx, nd[4] - sy
            local h = math.sqrt(dx * dx + dy * dy)
            if h > 350 and nd[5] < 400 then
                local k = math.floor((atan2(dy, dx) + math.pi) / (2 * math.pi) * 8) % 8 + 1
                sec[k] = sec[k] or {}
                table.insert(sec[k], { id, h })
            end
        end
    end
    for _, l in pairs(sec) do table.sort(l, function(a, b) return a[2] < b[2] end); for i = 1, math.min(3, #l) do ids[#ids + 1] = l[i][1] end end
    if #ids < 8 then return end
    seek = { ids = ids, i = 1, f = 0, raw = {}, saved = saved, sx = sx, sy = sy, say = say, key = S.key, inside = inside }
    pcall(C_SuperTrack.SetSuperTrackedMapPin, (Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode) or 2, ids[1])
end
local function SeekDone()
    local p = seek
    seek = nil
    pcall(ns.DungeonLocator.Restore, p.saved)
    local W, H = UIParent:GetSize()
    local x, y, bad, n = SolveSpot(p.raw, p.sx, p.sy, H / W)
    local rec = { when = date and date("%H:%M:%S") or time(), key = p.key, x = x, y = y, bad = bad, n = n, all = #p.raw, sx = p.sx, sy = p.sy, raw = {} }
    for i, r in ipairs(p.raw) do rec.raw[i] = ("%d,%.5f,%.5f"):format(r.id, r[4], r[5]) end
    local msg
    if not x then msg = (T("자리 찾기: 쓸 만한 표시가 모자라요 (%d)")):format(n or 0)
    elseif not p.inside then
        local ok, a, b = pcall(UnitPosition, "player")
        if ok and type(a) == "number" then
            rec.tx, rec.ty = a, b
            rec.err = math.sqrt((a - x) ^ 2 + (b - y) ^ 2)
            msg = (T("자리 찾기: 진짜 자리와 %.0fm 차이 · 표시 %d개 · 어긋남 %.2f")):format(rec.err, n, bad)
        end
    else
        -- 길에서 40야드 안이고 어긋남이 작을 때만 「여기쯤」을 옮겨요
        local best, bd
        for _, q in ipairs(S.track or {}) do
            local wx, wy = ToWorld(q[1], q[2] / MAP_W, q[3] / MAP_H)
            if wx then local d = math.sqrt((wx - x) ^ 2 + (wy - y) ^ 2); if not bd or d < bd then best, bd = q, d end end
        end
        rec.off, rec.at0, rec.at1 = bd, S.at, best and best[4]
        if best and bd < 40 and bad < 1.5 and p.key == S.key then
            if math.abs(best[4] - S.at) > 20 then S.at = best[4]; S.manual = nil; sig = nil end
            S.over = 0
            msg = (T("자리 찾기: 길에서 %.0fm · 여기쯤을 맞췄어요 · 표시 %d개 · 어긋남 %.2f")):format(bd, n, bad)
        else msg = (T("자리 찾기: 믿기 어려워서 안 옮겼어요 · 길에서 %.0fm · 표시 %d개 · 어긋남 %.2f")):format(bd or -1, n, bad) end
    end
    local list = DB().navSeek or {}
    list[#list + 1] = rec
    while #list > 25 do table.remove(list, 1) end
    DB().navSeek = list
    if p.say and msg then Say(msg) end
end
local kf = CreateFrame("Frame")
kf:SetScript("OnUpdate", function(_, el)
    local p = seek
    if not p then
        -- 저절로 맞추기 (켰을 때만): 싸움 밖 · 화면을 돌리지 않을 때 12초마다
        if DB().doverSeek ~= true then return end
        seekNext = seekNext - el
        if seekNext > 0 then return end
        seekNext = 1
        if not (IsInInstance and IsInInstance()) or fake or not S.key or InCombatLockdown() then return end
        if IsMouselooking and IsMouselooking() then return end
        if small and (small:IsShown() or large:IsShown()) then seekNext = 12; SeekStart(false) end
        return
    end
    if InCombatLockdown() then seek = nil; pcall(ns.DungeonLocator.Restore, p.saved); return end
    p.f = p.f + 1
    if p.f < 2 then return end
    local id = p.ids[p.i]
    local okT, k, t = pcall(C_SuperTrack.GetSuperTrackedMapPin)
    local f = Val(C_Navigation.GetFrame)
    if okT and not Secret(t) and t == id and type(f) ~= "string" then
        local ok, x, y = pcall(f.GetCenter, f)
        if ok and type(x) == "number" and not Secret(x) then
            local W, H = UIParent:GetSize()
            local nd = D.taxi[id]
            p.raw[#p.raw + 1] = { nd[3], nd[4], nd[5], (x - W / 2) / (W / 2), (y - H / 2) / (W / 2), id = id }
        end
    end
    p.i, p.f = p.i + 1, 0
    if not p.ids[p.i] then
        local ok, err = pcall(SeekDone)
        if not ok then seek = nil; Say("자리 찾기 오류: " .. tostring(err)) end
        return
    end
    pcall(C_SuperTrack.SetSuperTrackedMapPin, (Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode) or 2, p.ids[p.i])
end)

SLASH_LEELDOVER1 = "/르엘던전지도"
SLASH_LEELDOVER2 = "/leeldmap"
SlashCmdList.LEELDOVER = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local a, b = msg:match("^(%S*)%s*(.-)$")
    if a == "크게" or a == "big" then _G.LeelMap_OverBig()
    elseif a == "위층" or a == "이전층" or a == "prev" then _G.LeelMap_OverFloor(-1)
    elseif a == "아래층" or a == "다음층" or a == "next" then _G.LeelMap_OverFloor(1)
    elseif a == "옮기기" or a == "move" then _G.LeelMap_OverMove()
    elseif a == "처음으로" or a == "reset" then _G.LeelMap_OverReset()
    elseif a == "상태" or a == "status" then Status()
    elseif a == "위치시험" or a == "postest" then ProbeStart()
    elseif a == "한바퀴" or a == "spin" then SpinStart()
    elseif a == "자리" or a == "seek" then SeekStart(true)
    elseif a == "자리저절로" or a == "autoseek" then
        DB().doverSeek = not (DB().doverSeek == true) or nil
        Say(DB().doverSeek and T("자리 저절로 맞추기 (시험): 켜짐 · 싸움 밖에서 12초마다") or T("자리 저절로 맞추기 (시험): 꺼짐"))
    elseif a == "다음" or a == "step" then
        if fake then
            local p = Plan(previewKey)
            if p.tgt then local e = p.tgt[9]; fake.done[(e and e[1]) or ("s:" .. p.tgt[5])] = true; fake.lastEnc = e and e[1] else fake.done, fake.lastEnc = {}, nil end
            S.floor = nil; sig = nil
        end
    elseif a == "보기" or a == "view" then _G.LeelMap_OverPreview(b ~= "" and (FindKey(b) or "stratholme_ud") or nil)
    elseif a == "층별" or a == "layers" then
        -- 세 층이 한 장에 겹친 던전 (가라앉은 사원): 겹치는 순서마다 한 장씩 저절로 찍어요 · 파일 = 게임 폴더의 Screenshots
        local k = FindKey(b ~= "" and b or "sunkentemple")
        if not k then Say(T("그런 던전을 못 찾았어요")) return end
        if ns.shotBusy or InCombatLockdown() then return end
        local f = byKey[k].floors[1]
        local mm = D.floors[f] and D.floors[f].mm or D.mini and D.mini[f] or {}
        local top, i = 0, 0
        for _, p in ipairs(mm) do top = math.max(top, p[14] or 0) end
        if previewKey then _G.LeelMap_OverPreview(nil) end
        _G.LeelMap_OverPreview(k); ShotMode(true); bigOn = true; ns.shotBusy = true
        local get, set = C_CVar and C_CVar.GetCVar or GetCVar, C_CVar and C_CVar.SetCVar or SetCVar
        local okf, was = pcall(get, "screenshotFormat"); pcall(set, "screenshotFormat", "png")
        Say((T("층별 그림 찍기: %d장 · %d초쯤 그대로 두세요")):format(top + 1, (top + 1) * 3 + 2))
        ns.DungeonOverRefresh()
        local function Next()
            if i > top or not shot then
                ns.shotLayer, ns.shotBusy = nil, nil
                if okf and was then pcall(set, "screenshotFormat", was) end
                if shot then ShotMode(false) end
                bigOn = false; previewKey, fake = nil, nil; Hide(); Say(T("층별 그림 찍기: 다 찍었어요")) return
            end
            ns.shotLayer = i; ns.DungeonOverRefresh(); i = i + 1
            C_Timer.After(1.2, function() pcall(Screenshot) end); C_Timer.After(3, Next)
        end
        C_Timer.After(2, Next)          -- 그림이 다 불러와지게 잠깐 기다려요
    elseif a == "그림" or a == "shot" then
        if shot and b == "" then ShotMode(false); bigOn = false; previewKey, fake = nil, nil; Hide(); Say(T("그림 찍기: 끝")) return end
        local k = FindKey(b ~= "" and b or "ragefire")
        if not k then Say(T("그런 던전을 못 찾았어요")) return end
        if previewKey then _G.LeelMap_OverPreview(nil) end
        _G.LeelMap_OverPreview(k); ShotMode(true); bigOn = true; ns.DungeonOverRefresh()
        Say(T("그림 찍기: 이대로 화면을 찍어 주세요 · 다음 층 = /르엘던전지도 다음층 · 끝 = /르엘던전지도 그림"))
    elseif a == "정문" or a == "후문" or a == "정비용" or a == "main" or a == "service" then
        local _, _, _, _, _, _, _, iid = GetInstanceInfo()
        if not (IsInInstance and IsInInstance()) or (issecretvalue and issecretvalue(iid)) or iid ~= 329 then Say(T("스트라솔름 안에서만 바꿀 수 있어요")) return end
        DB().wingPick = { key = (a == "정문" or a == "main") and "stratholme" or "stratholme_ud", inst = 329 }
        sig = nil; Say(T(DB().wingPick.key == "stratholme" and "정문 쪽 길로 바꿨어요" or "정비용 (남작) 쪽 길로 바꿨어요"))
    elseif a == "길" or a == "way" then          -- 길 고르기 (던전 밖에서 미리 볼 때도): /르엘던전지도 길 심판장
        local key = previewKey or DX.CurrentKey() or "blackrockdepths"
        local W, hit = D.ways and D.ways[key], nil
        for _, w in ipairs(W or {}) do if w.ko and b and b ~= "" and (w.ko == b or w.id == b) then hit = w end end
        if not (W and W[1].ko) then Say(T("이 던전은 길이 하나예요")) return end
        ns.DungeonWaySet(key, hit)
        if not hit then ns.DungeonWayAll(key) end
        ns.DungeonWayTouch(); sig = nil
        Say(hit and T(hit.ko) .. " · " .. T(hit.tip) or T("모두 잡는 길 · 다른 길 = /르엘던전지도 길 제왕 · 심판장 · 열쇠"))
    elseif a == "공물" or a == "tribute" then
        local on = not ns.TribOn("diremaul_north")
        ns.DungeonTribSet("diremaul_north", on); sig = nil
        Say(on and T("혈투의 전장 북쪽: 공물 런 길 (우두머리를 살려 두고 왕만)") or T("혈투의 전장 북쪽: 원래 길 (모두 잡기)"))
    elseif a == "모형" or a == "model" then if DB().doverModel == false then DB().doverModel = nil else DB().doverModel = false end; sig = nil; Say(DB().doverModel == false and T("모형 지도: 꺼짐 (평평하게)") or T("모형 지도: 켜짐"))
    elseif a == "끄기" or a == "off" then DB().dover = false; Hide(); Say(T("던전 전체 지도: 꺼짐"))
    elseif a == "켜기" or a == "on" then DB().dover = nil; failed = nil; sig = nil; Say(T("던전 전체 지도: 켜짐"))
    else Say(T("/르엘던전지도 크게 · 다음층 · 이전층 · 옮기기 · 처음으로 · 보기 (던전 이름) · 켜기 · 끄기 · 상태")) end
end

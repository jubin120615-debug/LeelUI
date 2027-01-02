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
    -- 스칼로맨스 강당: 가운데가 트인 방이라 질러가요 (2027-01-02 영상 · 북쪽 문 → 남쪽 문 · 북쪽 문 → 동쪽 문 · 마르두크 → 동쪽 문 · 남쪽 문 → 동쪽 문)
    scholomance = { { 307, { 0.5314, 0.5574, 0.5200, 0.6400, 0.5090, 0.7280, 0.4955, 0.7750, 0.4870, 0.8220 } },
        { 307, { 0.5314, 0.5574, 0.5600, 0.6000, 0.5900, 0.6400, 0.6080, 0.6450 } },
        { 307, { 0.4553, 0.6260, 0.5200, 0.6400, 0.5800, 0.6500, 0.6020, 0.6590 } },
        { 307, { 0.4900, 0.8180, 0.5000, 0.7700, 0.5300, 0.7250, 0.5620, 0.6910, 0.6020, 0.6590 } } },
}
-- 한 지도에 높이가 둘 겹친 던전: 큰길의 [몇 번째 구간] = 위층 · 거기서 뛰어내리는 자리 (한쪽으로만)
--   겹쳐 지나가는 두 길을 이어 버리면 계단을 건너뛰고 질러가요 (서쪽: 텐드리스를 빼면 길이 아래로 그려지던 일 · 2026-12-30)
local UPPER = { diremaul_west = { [3] = { 0.262, 0.445 } } }
-- 뛰어내리는 자리 = 거꾸로는 못 올라가요 · [던전] = { { 층, u, v, 다음 층, u, v } }
ns.ONEWAY = { blackrockdepths = { { 243, 0.4528, 0.8665, 242, 0.4645, 0.5731 }, { 242, 0.5477, 0.3332, 243, 0.5419, 0.6033 } }, lowerblackrock = { { 253, 0.419, 0.468, 253, 0.417, 0.4845 }, { 253, 0.417, 0.4845, 253, 0.416, 0.503 }, { 253, 0.479, 0.5165, 250, 0.4985, 0.512 }, { 251, 0.5386, 0.6695, 251, 0.5255, 0.669 }, { 251, 0.5255, 0.669, 250, 0.526, 0.692 },
    { 255, 0.5604, 0.5665, 255, 0.5607, 0.5876 }, { 254, 0.386, 0.61, 252, 0.3785, 0.625 } } }
function ns.OneWay(key, f, u, v, f2, u2, v2)
    for _, q in ipairs(ns.ONEWAY[key] or {}) do
        if q[1] == f and q[4] == f2 and math.abs(q[2] - u) + math.abs(q[3] - v) + math.abs(q[5] - u2) + math.abs(q[6] - v2) < 0.003 then return true end
    end
end
-- 위아래로 겹친 길: 이 칸 안에서는 옆 길과 잇지 않아요 (성난불길 협곡: 오르막길 밑의 오글플린트 굴) · [던전] = { 층, u0, v0, u1, v1 }
ns.NOJOIN = { ragefire = { 213, 0.565, 0.365, 0.618, 0.470 } }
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
                elseif prev and ns.OneWay(key, N[prev][1], j > 1 and pts[j - 2] or N[prev][2], j > 1 and pts[j - 1] or N[prev][3], f, pts[j], pts[j + 1]) then N[id].ow = q < n or nil; E[prev][#E[prev] + 1] = { id, math.max(N[prev][1] ~= f and 5 or 0, Dist(prev, id)) }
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
    local no = ns.NOJOIN[key]
    local cell = {}
    for i, n in ipairs(N) do
        local cx, cy = math.floor(n[4] / 6.5), math.floor(n[5] / 6.5)
        for ax = cx - 1, cx + 1 do for ay = cy - 1, cy + 1 do
            for _, o in ipairs(cell[n[1] .. ":" .. ax .. ":" .. ay] or {}) do if o < i - 1 and not (no and n[1] == no[1] and n[2] > no[2] and n[2] < no[4] and n[3] > no[3] and n[3] < no[5]) and not N[o].ow and not N[i].ow and N[o].up == N[i].up and Dist(i, o) < 6.5 then Join(i, o) end end
        end end
        local k = n[1] .. ":" .. cx .. ":" .. cy
        cell[k] = cell[k] or {}; table.insert(cell[k], i)
    end
    -- 지름길의 두 끝을 같은 층에서 가장 가까운 길 위 자리에 이어요
    for _, cut in ipairs(CUTS[key] or {}) do
        local n0 = #N
        Lay(cut[1], cut[2], nil)
        local n1 = #N
        local far = math.min(60, Dist(n0 + 1, n1) * 0.7)
        local function Hook(id, other)
            local b, bd
            for i = 1, n0 do if N[i][1] == cut[1] and i ~= other then local d = Dist(id, i); if (not bd or d < bd) and (not other or Dist(i, other) > far) then b, bd = i, d end end end
            if b and bd < 12 then Join(id, b) end          -- 길이 바로 옆에 있을 때만 (멀리 잇으면 벽을 뚫어요)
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
    for i, st in ipairs(route.stops) do if st[1] == "boss" then if DX.Skipped and DX.Skipped(key, st, not (ns.ROOMPASS and ns.ROOMPASS[key])) then any = true else stops[#stops + 1] = i end end end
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
    if v and v > 6.5 and v < 13 then S.pace = v end          -- 숨기기 전 내 달리기 속도 (표범 · 신발 마법부여)
    v = v or (Held("MOVEBACKWARD") and not Held("MOVEFORWARD") and 4.5) or S.pace or 7      -- 속도를 숨기면 보통 달리기로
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
    if plan.key == "lowerblackrock" then return end          -- 우두머리를 건너뛰고 지나가는 파티가 많아서 되돌아간 걸로 잘못 봤어요 (방 이름으로 맞춰요)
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
-- 앞 방(from)이 있던 층에서 이 층(floor)으로 넘어오는 문의 자리: 방 가운데(at) 앞 200m 안 · 지금 짐작에서 150m 안
function ns.FloorDoor(key, from, floor, at)
    local f0; for _, r in ipairs(from and D.rooms[key] or {}) do if r[1] == from or r[2] == from then f0 = r[3] end end
    if not f0 or f0 == floor then return end
    local e, prev
    for _, q in ipairs(S.track or {}) do
        if prev == f0 and q[1] == floor and q[4] <= at + 1 and at - q[4] < 200 and math.abs(q[4] - S.at) < 150 then e = q[4] end
        prev = q[1]
    end
    return e
end
-- 방 이름이 바뀌는 그 자리 (실제 판 영상에서 잰 경계 · 앞방 > 뒷방 · 이름 없는 복도는 빈칸) · 지금 짐작에서 가장 가까운 지점
ns.ROOMEDGE = { scholomance = {          -- 2027-01-02
    ["소환의 방>"] = { 307, 0.4040, 0.2450, 45 }, [">대형 납골당"] = { 307, 0.3450, 0.5500 }, ["대형 납골당>"] = { 307, 0.3580, 0.5900 },
    [">스칼로맨스 강당"] = { 307, 0.5265, 0.5430 }, ["스칼로맨스 강당>"] = { 307, 0.5050, 0.7450 }, [">교장의 연구실"] = { 308, 0.6110, 0.5150 },
    ["교장의 연구실>저주받은 자의 전당"] = { 308, 0.7850, 0.4800 }, ["저주받은 자의 전당>교장의 연구실"] = { 308, 0.7850, 0.4800 },
    ["교장의 연구실>집회실"] = { 308, 0.7270, 0.5580 }, ["집회실>교장의 연구실"] = { 308, 0.7270, 0.5700 } } }
function ns.RoomEdge(key, a, b)
    local e = a ~= false and ns.ROOMEDGE[key]; e = e and e[(a or "") .. ">" .. (b or "")]
    if not e or not S.track then return end
    local best, bd
    for i = 1, #S.track - 1 do          -- 길을 잘게 나눠서 25야드 안을 지나는 곳들 중
        local p, q = S.track[i], S.track[i + 1]
        if p[1] == e[1] and q[1] == e[1] and q[4] > p[4] then
            local ux, uy = q[2] - p[2], q[3] - p[3]
            local f = math.max(0, math.min(1, ((e[2] * MAP_W - p[2]) * ux + (e[3] * MAP_H - p[3]) * uy) / math.max(1e-6, ux * ux + uy * uy)))
            local d = math.sqrt((p[2] + ux * f - e[2] * MAP_W) ^ 2 + (p[3] + uy * f - e[3] * MAP_H) ^ 2) * YardsPerPx(e[1])
            local at = p[4] + (q[4] - p[4]) * f
            if d <= 25 then local w = math.abs(at - S.at) + d * 4; if not bd or w < bd then best, bd = at, w end end
        end
    end
    if best and math.abs(best - S.at) <= (e[4] or 260) then return best end
end
local function TrackFloor(key, plan, el)
    if S.key ~= key then
        S.key, S.floor, S.manual, S.room, S.tgt, S.track, S.seen, S.at = key, nil, nil, nil, nil, nil, nil, 0
    end
    local run = plan.run
    if run.redo and not fake then S.track, run.at, S.lastRoom, S.wx, run.redo = nil, nil, run.redo, nil, nil end          -- 길을 잘못 짚었던 것: 새 길에서 방 이름으로 다시 찾아요
    -- 다음 우두머리가 바뀌면 그 앞 우두머리 자리에서 새로 (다시 불러오기 뒤엔 저장해 둔 자리)
    if S.tgt ~= (plan.tgt or false) or not S.track or S.pick ~= plan.pick then
        -- 직팟을 바꿨으면: 지금 서 있는 자리를 새 길 위에서 다시 찾아요
        local ox, oy, of
        -- 안 잡고 지나가서 다음 차례만 바뀐 것도: 서 있던 자리 그대로
        local passed = not fake and S.tgt and plan.tgt and S.enc ~= nil and S.enc == (run.lastEnc or false) and not DX.StopDone(run, S.tgt)
        if S.track and (S.pick ~= plan.pick or S.keep or passed) and S.at > 0 then of, ox, oy = SpotAt(S.track, S.at) end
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
        local go = yd
        if (S.owe or 0) > 0 then go = math.max(0, yd - S.owe); S.owe = S.owe - yd end          -- 우두머리를 뒤로 끌어와 잡은 만큼은 제자리
        local want, was = S.at + go, S.at
        S.at = math.max(0, math.min(S.total * 0.97, want))
        if want > S.at + 0.01 then S.over = (S.over or 0) + want - S.at elseif S.at < was then S.over = 0 end
    end
    if lo > 0 and S.at < lo + 1 then S.at = lo + 1; SW.at = S.at; S.wx = nil end      -- 점들은 그대로 둬요 (붙들어 두면 표시가 안 움직여요)
    if not fake then ns.FallStep(key, plan) end
    if not fake then GoingBack(plan, yd, face and face + turn) end
    -- 둠하울을 안 부르고 지나갔으면 (우두머리 자리를 한참 지나 걸음): 다음 우두머리로
    if not fake and key == "lowerblackrock" and plan.tgt and plan.tgt[6] == "Urok Doomhowl" and (S.over or 0) > 40 then run.pass = run.pass or {}; run.pass["Urok Doomhowl"] = true; S.keep = true end
    -- 방 이름이 바뀌면 그 방 자리로
    local rm = not fake and DX.RoomHere(key) or nil
    local rn = rm and rm.name or nil
    if run.refix then run.refix = run.refix > 1 and run.refix - 1 or nil; S.room = false end          -- 길이 막 바뀌었으면 방 자리로 다시 맞춰요
    local edge = rn ~= S.room and not fake and ns.RoomEdge(key, S.room, rn) or nil
    if rn ~= S.room and S.room and not fake then          -- 방을 나왔으면 그 방 안의 안 잡아도 되는 우두머리는 지나친 거예요
        local ps = ns.ROOMPASS[key] and ns.ROOMPASS[key][S.room .. ">"]
        if ps then run.pass = run.pass or {}; for _, n in ipairs(ps) do run.pass[n] = true end end
    end
    if edge then
        S.room, S.at, S.wx, S.over, S.manual, S.doorIn = rn, edge, nil, 0, nil, nil
        if rn then S.lastRoom = rn end
    elseif rn ~= S.room then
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
                -- 다른 층에서 막 넘어온 거면 방 가운데가 아니라 그 층이 시작되는 문 앞이에요 (스칼로맨스 소환의 방에서 표시가 50m 앞서 있던 일)
                local e0 = not rm.exact and not known and ns.FloorDoor(key, from, rm.floor, at) or nil
                if e0 then if S.at < e0 or S.at > at + 45 then S.at = e0 + 1; S.wx = nil end
                elseif rm.exact or math.abs(at - S.at) > 45 and not known then S.at = at; S.wx = nil end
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
                local pl = S.pullAt
                if e == run.lastEnc and pl and pl[5] == bs then          -- 끌어와 잡았으면: 서 있던 자리 (새 길이 거기를 지나면 그 점 · 아니면 우두머리 자리까지 걸을 만큼은 제자리)
                    local at = Nearest(S.track, pl[1], pl[2], pl[3], 25)
                    if at then S.at, S.owe = at, nil else S.at, S.owe = BossAt(plan, bs) or S.at, pl[4] end
                    S.over, S.manual, S.wx, S.pullAt, S.pull, S.pullS = 0, nil, nil, nil, nil, nil
                elseif e == run.lastEnc then local at = BossAt(plan, bs); if at then S.owe = bs[6] == "Mother Smolderweb" and 40 or nil; S.at, S.over, S.manual, S.wx = at, 0, nil, nil end end
            end end
        end
    end
    -- 우두머리와 싸우는 중이면 그 자리에 붙어 있어요 (길을 벗어나 곧장 걸어 들어가도)
    local ft = not fake and ns.DungeonFight
    if ft and ft.key == key then
        local at = BossAt(plan, ft.s)
        --   길 따라 거의 다 왔으면 (우두머리 앞 120야드 안 · 같은 층) 그대로 둬요: 문 앞으로 끌어와 잡는 일이 많아요 (스칼로맨스 들창어금니 · 라스)
        if at and S.pullS ~= ft.s then S.pullS, S.pull = ft.s, S.at < at - 6 and S.at > at - 120 and SpotAt(S.track, S.at) == ft.s[2] and (S.over or 0) < 30 end
        if at and S.pull then local f, x, y = SpotAt(S.track, S.at); S.pullAt = f and { f, x, y, math.max(0, at - S.at), ft.s } or nil end
        if at and not S.pull then S.at, S.over, S.manual, S.wx = math.max(0, math.min(at, S.total) - 6), 0, nil, nil end
    end
    -- 아는 우두머리 · 희귀 몹이 보이면 그 앞으로
    local sn = not fake and ns.DungeonSeen and ns.DungeonSeen() or nil
    --   (앞 우두머리를 건너뛰어 다음 차례가 막 바뀌었을 때: 조금 전에 본 것도 써요 · 지그리스 앞인데 둠하울 방에서 시작하던 일)
    local late = sn and sn.s and sn.s == plan.tgt and S.seenTgt ~= plan.tgt and GetTime() - sn.t < 45
    if sn and sn.key == key and sn.s and (late or sn.s ~= S.seen and GetTime() - sn.t < 5) then
        S.seen = sn.s
        if key == "lowerblackrock" and plan.tgt and plan.tgt[6] == "Urok Doomhowl" and sn.s[2] >= 254 then run.pass = run.pass or {}; run.pass["Urok Doomhowl"] = true end      -- 위층 우두머리가 보이면 둠하울은 지나친 것
        if sn.s == plan.tgt then S.seenTgt = plan.tgt end
        local at = BossAt(plan, sn.s)
        if at then
            at = math.max(0, at - 30)
            if math.abs(at - S.at) > 30 then S.at = at end
            S.manual, S.over = nil, 0
        end
    end
    if rm and key == "lowerblackrock" then rm = DX.RoomHere(key) end          -- 여러 층에 걸친 이름: 방금 옮긴 자리로 다시 짚어요
    local fl = SpotAt(S.track, S.at)
    -- 방 이름이 알려 준 층이 짐작과 다르면 길에서 그 층이 시작되는 곳으로
    if rm and fl and rm.floor ~= fl then
        local b, bd
        for _, p in ipairs(S.track) do if p[1] == rm.floor then local d = math.abs(p[4] - S.at); if not bd or d < bd then b, bd = p, d end end end          -- 지금 짐작에서 가장 가까운 그 층 자리
        if b then S.at = b[4] + (b[4] < S.at and -0.5 or 0.5); S.at = math.max(0, S.at); fl = SpotAt(S.track, S.at); if fl ~= rm.floor then S.at = b[4]; fl = b[1] end end
    end
    if rm and rm.max then          -- 이름이 안 바뀌었으면 그 경계를 넘지 않았어요
        local q = Nearest(S.track, rm.max[1], rm.max[2] * MAP_W, rm.max[3] * MAP_H, 12)
        if q and S.at > q - 1 then S.at, S.over = math.max(0, q - 1), 0; fl = SpotAt(S.track, S.at) end
    end
    if rm and rm.min then          -- 이 이름이 시작되는 자리보다 뒤로는 안 가요
        local q = Nearest(S.track, rm.min[1], rm.min[2] * MAP_W, rm.min[3] * MAP_H, 12)
        if q and S.at < q + 1 then S.at, S.wx, SW.at = q + 1, nil, q + 1; fl = SpotAt(S.track, S.at) end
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
    if info and not info.tiles and info.tiles ~= false then          -- 자료에 그림이 없으면 게임 지도에서 직접 받아요 (달라란 하수도)
        local ok, l = pcall(function() return C_Map.GetMapArtLayerTextures(floor, 1) end)
        info.tiles = ok and type(l) == "table" and #l >= 12 and l or false
    end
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
    onyxia = {          -- 길 안내 (2027-01-02 한국어 영상)
        { 248, 0.4335, 0.3700, "용암 사이 통로로 내려가기", "Down the tunnel between the lava", step = "go", easy = true, tgt = "Onyxia" },
        { 248, 0.5500, 0.7660, "왼쪽으로 돌아 방 입구로", "Around to the left, to the lair entrance", step = "go", easy = true, tgt = "Onyxia" },
        { 248, 0.3398, 0.2094, "입구", "Entrance" },
    },
    barrowdeeps = {          -- 길 안내 (2027-01-02 9명 올킬 영상 · 한국어 영상 · 로그 좌표)
        { 1030521, 0.1300, 0.5879, "호수 왼쪽으로 지나 북쪽으로", "Past the lake, then north", step = "go", easy = true, tgt = "Well of Sorrow" },
        { 1030521, 0.1752, 0.4316, "서쪽 좁은 굴로", "West, into the narrow tunnel", step = "go", easy = true, tgt = "Well of Sorrow" },
        { 1030521, 0.1531, 0.2448, "버섯 숲 따라 동쪽으로", "East through the fungi", step = "go", easy = true, tgt = "Khalith the Dreadspinner" },
        { 1030521, 0.2656, 0.1909, "북쪽 거미 굴로", "North into the spider lair", step = "go", easy = true, tgt = "Khalith the Dreadspinner" },
        { 1030521, 0.2905, 0.2476, "나와서 동쪽 굴로", "Out, then the east tunnel", step = "go", easy = true, tgt = "Amethrax" },
        { 1030521, 0.3292, 0.3043, "남쪽 보랏빛 동굴로", "South into the purple cave", step = "go", easy = true, tgt = "Amethrax" },
        { 1030521, 0.3735, 0.4662, "서쪽 눈 동굴로", "West to the snow cave", step = "go", easy = true, tgt = "Chillhowl" },
        { 1030521, 0.2416, 0.6225, "남쪽 진흙 굴로", "South into the mud tunnel", step = "go", easy = true, tgt = "Elder Tangleclaw" },
        { 1030521, 0.3550, 0.7470, "길 따라 동쪽 끝까지", "Follow the path to the east end", step = "go", easy = true, tgt = "Elder Tangleclaw" },
        { 1030521, 0.2997, 0.5146, "가운데 계단으로 올라가기", "Up the stairs in the middle", step = "go", easy = true, tgt = "Del'lynar Songwood" },
        { 1030522, 0.2134, 0.5788, "큰 방에서 북쪽 문으로", "North door of the big hall", step = "go", easy = true, tgt = "Del'lynar Songwood" },
        { 1030522, 0.2029, 0.4873, "왼쪽 방으로", "Into the room on the left", step = "go", easy = true, tgt = "Del'lynar Songwood" },
        { 1030522, 0.2144, 0.7260, "큰 방을 지나 남쪽 복도로", "Through the hall, south corridor", step = "go", easy = true, tgt = "Ravus and Darlissa" },
        { 1030522, 0.3011, 0.6574, "큰 방에서 동쪽 복도로", "East corridor of the hall", step = "go", easy = true, tgt = "Sonya Darkhallow" },
        { 1030522, 0.3325, 0.6074, "북쪽 둥근 단상으로", "North to the round platform", step = "go", easy = true, tgt = "Sonya Darkhallow" },
        { 1030522, 0.3316, 0.2858, "북쪽 길 끝 방으로", "The room at the north end", step = "go", easy = true, tgt = "Umbrinoth" },
        { 1030521, 0.0812, 0.6529, "여명의 설원 쪽 입구", "Winterspring entrance" },
    },
    hyjalsummit = {          -- 길 안내 (2027-01-02 한국어 영상 · 로그 좌표)
        { 1029811, 0.2690, 0.3107, "북쪽 오르막으로", "North, up the path", step = "go", easy = true, tgt = "Old Gloomlurker" },
        { 1029812, 0.1910, 0.2387, "물 위를 지나 둥근 섬으로", "Over the water to the round island", step = "go", easy = true, tgt = "Gharalis the Abyssal" },
        { 1029812, 0.3422, 0.4058, "동쪽 굴 따라 끝까지", "East, along the tunnel to the end", step = "go", easy = true, tgt = "Kathris the Haunted" },
        { 1029811, 0.3443, 0.4035, "갈림길에서 동쪽 폐허로", "East to the ruins", step = "go", easy = true, tgt = "Ancient of Decay" },
        { 1029811, 0.5030, 0.3631, "다리를 건너 동쪽으로", "East, over the bridge", step = "go", easy = true, tgt = "Time-Lost Battalion" },
        { 1029811, 0.5999, 0.3107, "북쪽으로 돌아 올라가기", "Around to the north and up", step = "go", easy = true, tgt = "Sylvestris Dusksong" },
        { 1029811, 0.2679, 0.4519, "되돌아와 남쪽 눈길로", "Back, then south into the snow", step = "go", easy = true, tgt = "Anara Chillwind" },
        { 1029811, 0.2071, 0.6980, "눈길 따라 서쪽으로", "West, along the snow", step = "go", easy = true, tgt = "Elder Minderel" },
        { 1029811, 0.1184, 0.8417, "남쪽으로 돌아 언덕 위로", "Around the south, up the hill", step = "go", easy = true, tgt = "Tracker Stillwind" },
        { 1029811, 0.2636, 0.4923, "반달라 자리로 되돌아가기", "Back to where Bandalar stood", step = "go", easy = true, tgt = "Council of Thorns" },
        { 1029813, 0.4110, 0.4252, "나선 계단 끝 둥근 방", "The round room below", step = "go", easy = true, tgt = "Council of Thorns" },
    },
    stratholme = {          -- 2027-01-02 한국어 · 영어 영상 공략과 맞춰 봄
        { 317, 0.6690, 0.6060, "왼쪽 길로 · 오른쪽은 뒷문 쪽", "Left here; right leads to the back side", step = "go", easy = true, tgt = "Hearthsinger Forresten" },
        { 317, 0.6010, 0.4930, "철문은 다 같이 지나기 · 닫혀요", "Pass the gate together, it shuts", step = "go", easy = true, tgt = "Hearthsinger Forresten" },
        { 317, 0.6240, 0.3040, "갈림길에서 오른쪽", "Right at the fork", step = "go", easy = true, tgt = "The Unforgiven" },
        { 317, 0.7120, 0.2060, "골목에 들어서면 보스가 나와요", "The boss appears in the alley", step = "go", easy = true, tgt = "The Unforgiven" },
        { 317, 0.6100, 0.3180, "갈림길에서 오른쪽 · 큰 철문으로", "Right at the fork, through the big gate", step = "go", easy = true, tgt = "Timmy the Cruel" },
        { 317, 0.4140, 0.2690, "광장 몹을 다 잡으면 티미 등장", "Clear the square and Timmy appears", step = "go", easy = true, tgt = "Timmy the Cruel" },
        { 317, 0.3440, 0.3170, "붉은십자군 열쇠로 건물 문 열기", "Open the building with the Scarlet Key", step = "go", easy = true, tgt = "Malor the Zealous" },
        { 317, 0.2460, 0.3730, "꺾어서 왼쪽 방 · 뒤에서 해골 주의", "Round the corner, left room; undead behind", step = "go", easy = true, tgt = "Malor the Zealous" },
        { 317, 0.2400, 0.4710, "나가서 바로 앞 문도 열쇠로", "Out, and key the door ahead", step = "go", easy = true, tgt = "Cannon Master Willey" },
        { 317, 0.1700, 0.5400, "왼쪽 길은 두고 앞으로 쭉", "Ignore the left path, go straight", step = "go", easy = true, tgt = "Cannon Master Willey" },
        { 317, 0.0610, 0.5560, "벽 등지기 · 대포로 지원군 정리", "Back to a wall, cannons for the adds", step = "go", easy = true, tgt = "Cannon Master Willey" },
        { 317, 0.1870, 0.5380, "문 나와서 오른쪽 복도로", "Out the door, right-hand corridor", step = "go", easy = true, tgt = "Archivist Galford" },
        { 317, 0.2310, 0.7330, "끝에서 왼쪽 방", "Left room at the end", step = "go", easy = true, tgt = "Archivist Galford" },
        { 317, 0.2560, 0.7620, "나가서 맞은편 방", "Out, then the room opposite", step = "go", easy = true, tgt = "Balnazzar" } },
    stratholme_ud = {          -- 2027-01-02 한국어 · 영어 영상 공략과 맞춰 봄
        { 318, 0.6770, 0.8650, "한 무리 잡고 오른쪽 집 뒤로", "One pack, then behind the right house", step = "go", easy = true, tgt = "Nerub'enkan" },
        { 318, 0.6200, 0.6150, "철문 열고 입구에서 당겨 잡기", "Open the gate, pull from the entrance", step = "go", easy = true, tgt = "Nerub'enkan" },
        { 318, 0.6370, 0.4950, "왼쪽 계단 위가 보스", "Left: the boss is up the steps", step = "go", easy = true, tgt = "Nerub'enkan" },
        { 318, 0.5400, 0.4830, "건물 안 수행사제 모두 잡기", "Kill every acolyte inside", step = "go", easy = true, tgt = "Baroness Anastari" },
        { 318, 0.6680, 0.4830, "입구 앞 지나 동쪽 건물로", "Past the entrance to the east building", step = "go", easy = true, tgt = "Baroness Anastari" },
        { 318, 0.7810, 0.4940, "건물 안 수행사제 모두 잡기", "Kill every acolyte inside", step = "go", easy = true, tgt = "Maleki the Pallid" },
        { 318, 0.7000, 0.3710, "좁은 골목으로 · 가고일 공포 주의", "Narrow alley, beware gargoyle fear", step = "go", easy = true, tgt = "Maleki the Pallid" },
        { 318, 0.7110, 0.1800, "건물 안 수행사제 모두 잡기", "Kill every acolyte inside", step = "go", easy = true, tgt = "Magistrate Barthilas" },
        { 318, 0.6300, 0.2410, "나와서 오른쪽 벽 따라 쭉", "Out, then follow the right wall", step = "go", easy = true, tgt = "Magistrate Barthilas" },
        { 318, 0.5380, 0.1870, "다 같이 철문 안으로 · 닫혀요", "Everyone through the gate, it shuts", step = "go", easy = true, tgt = "Ramstein the Gorger" },
        { 318, 0.4350, 0.1940, "몰려오는 해골 정리 후 문으로", "Clear the waves, then the door", step = "go", easy = true, tgt = "Baron Rivendare" } },
    upperblackrock = {          -- 2027-01-02 한국어 · 영어 영상 공략과 맞춰 봄
        { 1002295, 0.3670, 0.2500, "작은 방까지 다 비워야 문이 열려요", "Clear every side room to open the door", step = "go", easy = true, tgt = "Pyroguard Emberseer" },
        { 1002296, 0.3015, 0.2400, "제단 세 명이 누르면 시작", "Three people click the altar", step = "go", easy = true, tgt = "Pyroguard Emberseer" },
        { 1002296, 0.3020, 0.2990, "알방 · 알 밟지 말고 한 줄로", "Egg room: single file, avoid the eggs", step = "go", easy = true, tgt = "Warchief Rend Blackhand" },
        { 1002297, 0.3760, 0.2560, "위층 몹 정리 후 오른쪽으로", "Clear the upper hall, then right", step = "go", easy = true, tgt = "Warchief Rend Blackhand" },
        { 1002297, 0.4610, 0.2790, "다 같이 투기장으로 뛰어내리기", "Jump into the arena together", step = "go", easy = true, tgt = "Warchief Rend Blackhand" },
        { 1002297, 0.4800, 0.3540, "반대편 철문으로 나가기", "Leave by the opposite gate", step = "go", easy = true, tgt = "The Beast" },
        { 1002297, 0.5430, 0.3800, "갈림길에서 오른쪽", "Right at the junction", step = "go", easy = true, tgt = "The Beast" },
        { 1002297, 0.5720, 0.4695, "왼쪽 벽에 붙어 괴수 방으로", "Along the left wall to the Beast", step = "go", easy = true, tgt = "The Beast" },
        { 1002297, 0.5750, 0.4820, "방 나와서 서쪽 복도로", "Out, then the west corridor", step = "go", easy = true, tgt = "General Drakkisath" },
        { 1002297, 0.4860, 0.4620, "다리 몹은 방으로 당겨 잡기", "Pull the bridge guards back to the room", step = "go", easy = true, tgt = "General Drakkisath" } },
    diremaul_west = {          -- 2027-01-02 한국어 · 영어 영상 공략과 맞춰 봄
        { 236, 0.7400, 0.5180, "첫 수정탑 · 순찰 나무 먼저", "First pylon; tree patrols first", step = "go", easy = true, tgt = "Tendris Warpwood" },
        { 236, 0.4500, 0.5170, "계단 내려가면 큰 나무 보스", "Down the steps to the tree boss", step = "go", easy = true, tgt = "Tendris Warpwood" },
        { 237, 0.4860, 0.2510, "비탈은 지나치고 왼쪽 끝으로", "Pass the ramp, left to the end", step = "go", easy = true, tgt = "Magister Kalendris" },
        { 237, 0.3290, 0.1440, "아까 지나친 비탈로 올라가기", "Up the ramp you passed", step = "go", easy = true, tgt = "Illyanna Ravenoak" },
        { 236, 0.4280, 0.2350, "두 번째 수정탑 · 은신 유령 주의", "Second pylon; stealthed ghosts", step = "go", easy = true, tgt = "Illyanna Ravenoak" },
        { 236, 0.4840, 0.4610, "돌다리 건너 세 번째 수정탑", "Over the bridge to the third pylon", step = "go", easy = true, tgt = "Illyanna Ravenoak" },
        { 236, 0.2130, 0.4780, "아래 나무 보스 자리로 뛰어내리기", "Jump down to where the tree boss was", step = "go", easy = true, tgt = "Immol'thar" },
        { 238, 0.6160, 0.5870, "벽에 붙어 왼쪽 수정탑", "Along the wall to the left pylon", step = "go", easy = true, tgt = "Immol'thar" },
        { 238, 0.4740, 0.6960, "반대쪽 마지막 수정탑", "Last pylon on the other side", step = "go", easy = true, tgt = "Immol'thar" },
        { 238, 0.4500, 0.3830, "가운데로 · 순찰 피해서", "To the middle, dodge the patrols", step = "go", easy = true, tgt = "Immol'thar" },
        { 238, 0.5590, 0.3760, "수정탑 옆 통로 · 열쇠로 문 열기", "Passage by the pylon, use the key", step = "go", easy = true, tgt = "Prince Tortheldrin" },
        { 238, 0.6570, 0.2710, "오른쪽 비탈로 내려가기", "Down the ramp on the right", step = "go", easy = true, tgt = "Prince Tortheldrin" } },
    diremaul_north = {          -- 2027-01-02 한국어 · 영어 영상 공략과 맞춰 봄
        { 235, 0.6970, 0.8820, "순찰 지나가면 비탈로 내려가기", "Down the ramp after the patrol", step = "go", easy = true, tgt = "Guard Mol'dar" },
        { 235, 0.6950, 0.7120, "보스 뒤 비탈 올라가 왼쪽", "Ramp behind the boss, then left", step = "go", easy = true, tgt = "Stomper Kreeg" },
        { 235, 0.5810, 0.7080, "순찰부터 잡고 다음 마당으로", "Kill the patrol, then the next yard", step = "go", easy = true, tgt = "Guard Fengus" },
        { 235, 0.5350, 0.7750, "가운데 상자에서 안마당 열쇠", "Courtyard key in the middle chest", step = "go", easy = true, tgt = "Guard Fengus" },
        { 235, 0.3990, 0.7800, "안마당 열쇠로 문 열기", "Open the door with the courtyard key", step = "go", easy = true, tgt = "Guard Slip'kik" },
        { 235, 0.2690, 0.6430, "벽 뒤에서 슬립킥 기다리기", "Wait for Slip'kik behind the wall", step = "go", easy = true, tgt = "Guard Slip'kik" },
        { 235, 0.2390, 0.6730, "계단 올라가기", "Up the stairs", step = "go", easy = true, tgt = "Captain Kromcrush" },
        { 235, 0.2770, 0.6000, "왼쪽 벽 따라 문으로", "Along the left wall to the door", step = "go", easy = true, tgt = "Captain Kromcrush" },
        { 235, 0.3180, 0.6360, "안쪽 문 열쇠로 열기", "Use the inner door key", step = "go", easy = true, tgt = "Captain Kromcrush" },
        { 235, 0.3180, 0.4720, "하이에나만 잡고 쭉 가기", "Clear the hyenas, go straight", step = "go", easy = true, tgt = "Cho'Rush the Observer" } },
    scholomance = {          -- 2027-01-02 영상으로 확인 (직접 돈 판 + 한국어 · 영어 영상 공략)
        { 306, 0.6310, 0.5000, "문 나와서 왼쪽 계단 내려가기", "Out the door, down the left stairs", step = "go", easy = true },
        { 307, 0.4700, 0.1880, "오른쪽 벽 따라 몹 잡으며 가기", "Chamber: clear along the right wall", step = "go", easy = true },          -- 2027-01-02 실제 판 (가운데로 안 가요)
        { 307, 0.4740, 0.4780, "계단 올라가 철문으로 나가기", "Up the stairs, out the gate", step = "go", easy = true, tgt = "Rattlegore" },
        { 307, 0.3590, 0.6100, "새끼용 방 왼쪽 벽 따라 끝까지", "Whelp room: keep to the left wall", step = "go", easy = true, tgt = "Rattlegore" },
        { 307, 0.3580, 0.8600, "나가서 오른쪽 계단 내려가기", "Out, then down the stairs on the right", step = "go", easy = true, tgt = "Rattlegore" },
        { 307, 0.3590, 0.8000, "새끼용 방 지나가기 · 구멍 조심", "Back through the whelps, mind the hole", step = "go", easy = true, tgt = { ["Marduk Blackpool"] = true, ["Vectus"] = true, ["Ras Frostwhisper"] = true, ["Lorekeeper Polkelt"] = true } },
        { 307, 0.4220, 0.4710, "오른쪽 철문 열고 계단 내려가기", "Right: open the gate, down the stairs", step = "go", easy = true, tgt = { ["Marduk Blackpool"] = true, ["Vectus"] = true, ["Ras Frostwhisper"] = true, ["Lorekeeper Polkelt"] = true } },
        { 307, 0.5290, 0.5440, "받은 열쇠로 강당 문 열기", "Open the Viewing Room with the key", step = "go", easy = true, tgt = { ["Marduk Blackpool"] = true, ["Vectus"] = true, ["Ras Frostwhisper"] = true, ["Lorekeeper Polkelt"] = true } },
        { 307, 0.5090, 0.7280, "학생은 두고 맞은편 문으로", "Leave the students, far door", step = "go", easy = true, tgt = "Ras Frostwhisper" },
        { 309, 0.4010, 0.6400, "왼쪽 몹만 정리하며 끝까지", "Clear the left side, to the far end", step = "go", easy = true, tgt = "Ras Frostwhisper" },
        { 307, 0.6020, 0.6590, "강당 옆 철문으로 내려가기", "Down through the side gate", step = "go", easy = true, tgt = "Lorekeeper Polkelt" },
        { 308, 0.7290, 0.3400, "위층 북쪽 방 · 좀비가 많아요", "Upper floor, north room: many zombies", step = "go", easy = true, tgt = "Lorekeeper Polkelt" },
        { 308, 0.7860, 0.4810, "위층 동쪽 · 피투성이 방", "Upper floor, east: bloody room", step = "go", easy = true, tgt = "Doctor Theolen Krastinov" },
        { 308, 0.7280, 0.5750, "위층 남쪽 · 보라색 방", "Upper floor, south: purple room", step = "go", easy = true, tgt = "Instructor Malicia" },
        { 309, 0.6820, 0.4260, "아래층 남쪽 · 초록색 방", "Lower floor, south: green room", step = "go", easy = true, tgt = "The Ravenian" },
        { 309, 0.7400, 0.2970, "아래층 동쪽 방", "Lower floor, east room", step = "go", easy = true, tgt = "Lord Alexei Barov" },
        { 309, 0.6720, 0.2250, "아래층 북쪽 · 촛불 방", "Lower floor, north: candle room", step = "go", easy = true, tgt = "Lady Illucia Barov" } },
    blackrockdepths = {          -- 나락 직팟: 호드를 위야호 영상 미니맵으로 잰 길 (2027-01-02)
        { 243, 0.4310, 0.8920, "주둔지 북동쪽 창문으로", "To the window in the north-east corner", step = "go", easy = true, tgt = "Magmus", only = "lava" },
        { 242, 0.4794, 0.4608, "몹 무시하고 다 같이 쭉 달리기", "Ignore the mobs, run together", step = "go", easy = true, tgt = "Magmus", only = "lava" },
        { 243, 0.5210, 0.4894, "벽에 붙어 용암 가장자리로", "Hug the wall along the lava", step = "go", easy = true, tgt = "Magmus", only = "lava" },
        { 243, 0.5192, 0.4134, "용암 헤엄쳐 작은 섬으로", "Swim the lava to the small island", step = "go", easy = true, tgt = "Magmus", only = "lava" },
        { 243, 0.5716, 0.3361, "섬에서 체력 채우고 다리로", "Heal on the island, then the bridge", step = "go", easy = true, tgt = "Magmus", only = "lava" },
        { 243, 0.5934, 0.2366, "다리 지나 훈련강당으로", "Past the bridge, into the Lyceum", step = "go", easy = true, tgt = "Magmus", only = "lava" },
        { 242, 0.4386, 0.7461, "감금 구역 오른쪽 아래로 내려가기", "Down the lower right of the cells", step = "go", easy = true, tgt = "High Interrogator Gerstahn" },
        { 242, 0.5178, 0.8541, "되돌아 나와 오른쪽 벽 따라 쭉", "Back out, keep to the right wall", step = "go", easy = true, tgt = "Houndmaster Grebmar" },
        { 242, 0.4814, 0.5748, "원형 경기장은 지나쳐서 계속", "Pass the round arena, keep going", step = "go", easy = true, tgt = "Houndmaster Grebmar" },
        { 242, 0.5200, 0.6910, "원형 경기장 가운데로 들어가기", "Into the middle of the arena", step = "go", easy = true, tgt = "Ring of Law" },
        { 242, 0.4770, 0.6290, "경기장 왼쪽 문으로 나가기", "Leave by the west door of the arena", step = "go", easy = true, tgt = "Pyromancer Loregrain" },
        { 243, 0.5130, 0.9450, "경기장 위쪽 길로 빙 돌아 내려가기", "Around above the arena, then down", step = "go", easy = true, tgt = "Pyromancer Loregrain" },
        { 243, 0.5750, 0.8650, "불정령 나오는 길 건너기", "Across the road with fire elementals", step = "go", easy = true, tgt = "Warder Stilgiss & Verek" },
        { 243, 0.5750, 0.8650, "불정령 나오는 길 건너기", "Across the road with fire elementals", step = "go", easy = true, tgt = "Fineous Darkvire" },
        { 243, 0.5620, 0.7360, "계단 내려가 왼쪽 길로", "Down the stairs, then left", step = "go", easy = true, tgt = "Fineous Darkvire" },
        { 243, 0.4141, 0.8843, "큰 톱니바퀴 돌려서 길 잇기", "Turn the big cog to link the way", step = "go", easy = true, tgt = "General Angerforge" },
        { 243, 0.4730, 0.8090, "큰 문 위 길로 건너가기", "Cross over the top of the big gate", step = "go", easy = true, tgt = "General Angerforge" },
        { 243, 0.3830, 0.7770, "갈림길에서 왼쪽 · 서쪽 주둔지", "Left at the fork, West Garrison", step = "go", easy = true, tgt = "General Angerforge" },
        { 243, 0.3650, 0.8102, "반대편 길 끝 · 제조 공장", "Other end of the road, Manufactory", step = "go", easy = true, tgt = "Golem Lord Argelmach" },
        { 243, 0.3940, 0.6870, "선술집으로 들어가기", "Into the tavern", step = "go", easy = true, tgt = "Plugger Spazzring" },
        { 243, 0.4990, 0.6610, "맥주 6잔 사서 락노트에게 주기", "Buy 6 ales, give them to Rocknot", step = "go", easy = true, tgt = "Phalanx" },
        { 243, 0.5230, 0.6420, "부서진 뒷문으로 나가기", "Out through the broken back door", step = "go", easy = true, tgt = "Ambassador Flamelash" },
        { 243, 0.4690, 0.3720, "왼쪽 벽에 붙어서 쭉", "Keep to the left wall", step = "go", easy = true, tgt = "The Seven" },
        { 243, 0.4990, 0.2920, "소환사의 무덤으로 들어가기", "Into the Summoners' Tomb", step = "go", easy = true, tgt = "The Seven" },
        { 243, 0.5740, 0.2320, "상자 열고 열린 문으로", "Open the chest, then the open door", step = "go", easy = true, tgt = "Magmus" },
        { 243, 0.6500, 0.1570, "불꽃지기 횃불로 화로 2개 켜기", "Light 2 braziers with Flame Keeper torches", step = "go", easy = true, tgt = "Magmus" },
        { 243, 0.7220, 0.1210, "열린 문으로 쭉", "On through the opened door", step = "go", easy = true, tgt = "Magmus" },
        { 243, 0.8490, 0.1170, "옥좌 방 · 주변 몹부터 정리", "Throne room, clear the guards first", step = "go", easy = true, tgt = "Emperor Dagran Thaurissan" },
    },
    lowerblackrock = { { 253, 0.4187, 0.4700, "아치문 지나 오른쪽, 난간 넘기", "Through the arch, right, over the railing", left = true, step = "jump", to = { 0.4170, 0.4845 }, fall = true },
        { 253, 0.3683, 0.4224, "계단 올라가 오른쪽으로 뛰어내리기", "Up the stairs, then jump down to the right", step = "go", easy = true },
        { 253, 0.4165, 0.4930, "좁은 턱 끝에서 한 번 더 뛰기", "Off the end of the ledge, drop again", step = "jump", easy = true, to = { 0.4165, 0.5110 }, fall = true },
        { 251, 0.5372, 0.6694, "촛불 턱 올라가서 뛰어내리기", "Up on the candle sill, jump down", step = "jump", easy = true, to = { 0.5285, 0.6691 }, fall = true },
        { 251, 0.6114, 0.7171, "좁은 돌길 위로 쭉 · 양옆은 구덩이", "Stay on the narrow beam, pits on both sides", step = "go", easy = true },
        { 254, 0.3850, 0.7145, "오크들 있는 큰 방으로", "Into the large orc room", step = "go", easy = true, tgt = "Overlord Wyrmthalak" },
        { 254, 0.3700, 0.6420, "나무 다리 건너기", "Cross the wooden bridge", step = "go", easy = true, aside = true },
        { 255, 0.5560, 0.6320, "큰 방에서 오른쪽으로 빙 돌기", "Around the right side of the chamber", step = "go", easy = true, tgt = "Overlord Wyrmthalak" },
        { 255, 0.5870, 0.5960, "무너진 돌 비탈로 올라가기", "Up the fallen stone ramp", step = "go", easy = true, tgt = "Overlord Wyrmthalak" },
        { 255, 0.5604, 0.5665, "단 아래로 뛰어내리기", "Jump down off the platform", step = "jump", easy = true, to = { 0.5607, 0.5876 }, tgt = "Highlord Omokk" },
        { 250, 0.6505, 0.4905, "복도 끝까지 가서 오른쪽", "End of the corridor, then right", step = "go", easy = true, tgt = "War Master Voone" },
        { 250, 0.6316, 0.6035, "왼쪽 벽 따라 큰 방 돌기", "Keep to the left wall around the big room", step = "go", easy = true, tgt = "War Master Voone" },
        { 250, 0.5394, 0.6134, "앞쪽 작은 방으로 들어가기", "Into the small room ahead", step = "go", easy = true, tgt = "War Master Voone" },
        { 250, 0.5868, 0.6935, "오크 야영지 지나가기", "Through the orc camp", step = "go", easy = true, tgt = "Mother Smolderweb" },
        { 253, 0.4362, 0.6149, "오우거 앞 왼쪽 바위 틈 뛰어넘기", "Left before the ogres, jump the gap", step = "jump", easy = true, to = { 0.4250, 0.6215 }, tgt = "Quartermaster Zigris" },
        { 253, 0.4362, 0.6149, "오우거 앞 왼쪽 바위 틈 뛰어넘기", "Left before the ogres, jump the gap", step = "jump", easy = true, to = { 0.4250, 0.6215 }, tgt = "Halycon" },
        { 254, 0.4268, 0.7895, "갈림길에서 왼쪽 · 복도 끝 방", "Left at the fork, room at the end", step = "go", easy = true, tgt = "Quartermaster Zigris" },
        { 254, 0.3947, 0.7978, "갈림길 서쪽 끝 굴로 들어가기", "Into the den at the west end", step = "go", easy = true, tgt = "Halycon" },
        { 255, 0.513, 0.5985, "긴 복도 끝 큰 방으로", "Large chamber at the end of the corridor", step = "go", easy = true, tgt = "Overlord Wyrmthalak" },
        { 255, 0.44, 0.6, "들어온 복도로 되돌아 나가기", "Back out the way you came in", step = "go", easy = true, tgt = "Highlord Omokk" } },
    ragefire = {          -- 길 안내 (2027-01-02 로그 9판의 걸은 자리 · 공략 글과 맞춰)
        { 213, 0.6535, 0.4180, "용암 사이 길로 끝까지 내려가기", "Down between the lava to the end", step = "go", easy = true, tgt = "Oggleflint" },
        { 213, 0.6480, 0.6650, "오른쪽 첫 번째 아래 굴로", "First path on the right, the lower one", step = "go", easy = true, tgt = "Oggleflint" },
        { 213, 0.6070, 0.4200, "굴 끝까지 · 트로그 둘 먼저", "To the end, pull the two troggs first", step = "go", easy = true, tgt = "Oggleflint" },
        { 213, 0.6110, 0.6880, "굴에서 나와 옆 오르막길로", "Out of the cave, up the ramp beside it", step = "go", easy = true, tgt = "Taragaman the Hungerer" },
        { 213, 0.5520, 0.2950, "왼쪽 · 오크들 있는 굴로", "Left, to the orc cave", step = "go", easy = true, tgt = "Taragaman the Hungerer" },
        { 213, 0.5010, 0.4640, "오른쪽으로 돌아 용암 옆길로", "Right, along the lava", step = "go", easy = true, tgt = "Taragaman the Hungerer" },
        { 213, 0.4030, 0.4700, "왼쪽 다리로 · 순찰 조심", "Left onto the bridge, mind the patrols", step = "go", easy = true, tgt = "Taragaman the Hungerer" },
        { 213, 0.3380, 0.5510, "다리 건너 왼쪽 길로 쭉", "Over the bridge, then left", step = "go", easy = true, tgt = "Jergosh the Invoker" },
        { 213, 0.3050, 0.7330, "되돌아 나와 왼쪽 비탈길로", "Back out, up the ramp on the left", step = "go", easy = true, tgt = "Bazzalan" },
        { 213, 0.3650, 0.9090, "꼭대기까지 · 옆 이교도 먼저", "To the top, cultists first", step = "go", easy = true, tgt = "Bazzalan" },
    },
    shadowfang = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 310, 0.6164, 0.4565, "왼쪽으로 꺾어 감방으로", "Left, to the cells", step = "go", easy = true, tgt = "Rethilgore" },
        { 310, 0.5612, 0.6599, "죄수를 풀어주면 문을 열어줘요", "Free the prisoner, he opens the gate", step = "go", easy = true, tgt = "Razorclaw the Butcher" },
        { 310, 0.4306, 0.5822, "안마당 지나 부엌 문으로", "Across the yard to the kitchen", step = "go", easy = true, tgt = "Razorclaw the Butcher" },
        { 311, 0.4203, 0.4738, "식당 · 한 무리씩 뒤로 당기기", "Dining hall, pull the packs back", step = "go", easy = true, tgt = "Baron Silverlaine" },
        { 310, 0.2269, 0.8361, "복도 따라 쭉 · 침묵 조심", "Along the hall, mind the silence", step = "go", easy = true, tgt = "Commander Springvale" },
        { 316, 0.3706, 0.7846, "성벽 위 길 · 떨어지지 않게", "Along the wall top, don't fall", step = "go", easy = true, tgt = "Odo the Blindwatcher" },
        { 316, 0.6859, 0.7938, "성벽 길 따라 계속", "Keep to the wall top", step = "go", easy = true, tgt = "Deathsworn Captain" },
        { 312, 0.4551, 0.5923, "안쪽 벽은 멀리 · 이쪽 벽 붙기", "Stay off the far wall, hug this one", step = "go", easy = true, tgt = "Fenrus the Devourer" },
        { 313, 0.5933, 0.3463, "펜루스 뒤 문으로", "Through the door behind Fenrus", step = "go", easy = true, tgt = "Wolf Master Nandos" },
        { 315, 0.6073, 0.5023, "난도스 뒤 문으로", "Through the door behind Nandos", step = "go", easy = true, tgt = "Archmage Arugal" },
        { 310, 0.5567, 0.6558, "안마당 문", "Courtyard door", below = true, door = true }, { 310, 0.5964, 0.6004, "내리막", "Downhill", left = true }, { 313, 0.6245, 0.1910, "펜루스 뒤 문", "Door behind Fenrus", door = true }, { 315, 0.5906, 0.5121, "난도스 뒤 문", "Door behind Nandos", door = true } },
    wailingcaverns = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 279, 0.3686, 0.4118, "갈림길에서 왼쪽", "Left at the fork", step = "go", easy = true, tgt = "Lady Anacondra" },
        { 279, 0.2755, 0.4289, "앞쪽 턱에서 뛰어내리기", "Drop off the ledge", step = "go", easy = true, tgt = "Lord Cobrahn" },
        { 279, 0.1444, 0.4553, "언덕길 빙 돌아 꼭대기까지", "Around the hill path to the top", step = "go", easy = true, tgt = "Lord Cobrahn" },
        { 279, 0.1589, 0.5417, "아래 물길로 뛰어내리기", "Jump down to the water", step = "go", easy = true, tgt = "Kresh" },
        { 279, 0.3379, 0.3606, "물길 따라 동쪽으로 쭉", "East along the water", step = "go", easy = true, tgt = "Deviate Faerie Dragon" },
        { 279, 0.5743, 0.6322, "물길 끝에서 언덕길로", "Uphill where the water ends", step = "go", easy = true, tgt = "Deviate Faerie Dragon" },
        { 279, 0.5406, 0.8595, "빙 돌아 위로 올라가기", "Loop around and up", step = "go", easy = true, tgt = "Deviate Faerie Dragon" },
        { 279, 0.6861, 0.6219, "왼쪽 · 위쪽 굴로", "Left, the upper tunnel", step = "go", easy = true, tgt = "Deviate Faerie Dragon" },
        { 279, 0.7579, 0.3199, "횃불 있는 쪽으로", "Toward the torches", step = "go", easy = true, tgt = "Lord Pythas" },
        { 279, 0.8556, 0.3615, "돌아서 남쪽 길로", "Turn round, the south path", step = "go", easy = true, tgt = "Skum" },
        { 279, 0.8245, 0.5954, "왼쪽 벽 따라 쭉", "Follow the left wall", step = "go", easy = true, tgt = "Skum" },
        { 279, 0.8488, 0.7922, "서쪽 언덕길로", "West, up the path", step = "go", easy = true, tgt = "Lord Serpentis" },
        { 279, 0.6126, 0.8155, "틈 뛰어넘기 · 떨어지지 않게", "Jump the gap, don't fall", step = "go", easy = true, tgt = "Lord Serpentis" },
        { 279, 0.5393, 0.6499, "긴 굴 지나 서펜티스까지", "Through the long tunnel", step = "go", easy = true, tgt = "Lord Serpentis" },
        { 279, 0.5522, 0.4464, "뒤쪽 구멍으로 뛰어내리기", "Jump into the hole behind", step = "go", easy = true, tgt = "Mutanus the Devourer" },
        { 279, 0.4511, 0.3752, "물길 따라 처음 자리로", "Follow the water back to the start", step = "go", easy = true, tgt = "Mutanus the Devourer" },
        { 279, 0.4556, 0.5313, "나랄렉스의 신도에게 말 걸기", "Talk to the Disciple of Naralex", step = "go", easy = true, tgt = "Mutanus the Devourer" },
        { 279, 0.3134, 0.4043, "신도 따라가며 지키기", "Follow and guard the Disciple", step = "go", easy = true, tgt = "Mutanus the Devourer" },
        { 279, 0.4230, 0.5167, "나랄렉스의 신도", "Disciple of Naralex", below = true }, { 279, 0.2835, 0.3350, "1번 다른 자리", "1 may be here", above = true }, { 279, 0.3870, 0.3100, "1번 다른 자리", "1 may be here" }, { 279, 0.1595, 0.5196, "뛰어내리기", "Jump down" }, { 279, 0.6088, 0.8147, "틈 뛰어넘기", "Jump the gap", below = true }, { 279, 0.5358, 0.4188, "구멍 뛰어내리기", "Jump into the hole", left = true } },
    ruinsoflordaeron = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 1029991, 0.6305, 0.2560, "계단 내려가기", "Down the stairs", step = "go", easy = true, tgt = "Witherfang" },
        { 1029991, 0.6992, 0.2780, "벽 틈으로 지나가기", "Through the gap in the wall", step = "go", easy = true, tgt = "Witherfang" },
        { 1029991, 0.6858, 0.5466, "분수에서 오른쪽 건물로", "Right at the fountain, into the building", step = "go", easy = true, tgt = "The Butcher" },
        { 1029991, 0.5574, 0.7309, "낮은 담 넘어 지름길", "Jump the low wall, a shortcut", step = "go", easy = true, tgt = "Viktor the Vile" },
        { 1029991, 0.4193, 0.6730, "무덤가 집 · 벽난로 누르면 시작", "The graveyard house. Click the fireplace", step = "go", easy = true, tgt = "Viktor the Vile" },
        { 1029991, 0.4197, 0.6203, "건물 통로로 지나가기", "Through the building", step = "go", easy = true, tgt = "The Abandoned" },
        { 1029991, 0.4185, 0.5452, "동상 앞에 서면 시작", "Stand by the statue to start", step = "go", easy = true, tgt = "The Abandoned" },
        { 1029991, 0.3848, 0.4988, "울타리 넘어 탑 통로로", "Over the fence, to the tower passage", step = "go", easy = true, tgt = "Bjork" },
        { 1029991, 0.3796, 0.2829, "오른쪽 · 비요크는 돌아다녀요", "Right. Bjork walks around", step = "go", easy = true, tgt = "Bjork" },
        { 1029991, 0.4248, 0.4096, "남동쪽 길 따라 끝까지", "South-east path to the end", step = "go", easy = true, tgt = "Rath'mael" },
        { 1029991, 0.6317, 0.2560, "계단", "Stairs", above = true }, { 1029991, 0.6992, 0.2832, "벽 틈", "Gap in the wall" }, { 1029991, 0.5613, 0.7286, "낮은 담", "Low wall (jump)", below = true }, { 1029991, 0.4242, 0.5858, "건물 통로", "Passage", below = true }, { 1029991, 0.3815, 0.4966, "탑 통로", "Tower passage", above = true }, { 1029991, 0.3815, 0.2805, "탑 통로", "Tower passage", above = true }, { 1029991, 0.3883, 0.4481, "창문 (지름길)", "Window (shortcut)" } },
    hallofthanes = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 1030651, 0.4953, 0.7903, "왼쪽 계단으로 옆 복도", "Left, stairs to the side passage", step = "go", easy = true, tgt = "Faldrim Anvilmar" },
        { 1030651, 0.4383, 0.7772, "오른쪽으로 꺾어 복도 끝까지", "Right, to the end of the passage", step = "go", easy = true, tgt = "Faldrim Anvilmar" },
        { 1030651, 0.4375, 0.6345, "오른쪽 계단으로 큰 방에", "Right, stairs to the big hall", step = "go", easy = true, tgt = "Faldrim Anvilmar" },
        { 1030651, 0.5170, 0.6299, "동쪽 계단으로 나가기", "Out by the east stairs", step = "go", easy = true, tgt = "Infurnus" },
        { 1030651, 0.5964, 0.6710, "왼쪽 · 무덤방으로", "Left, into the tombs", step = "go", easy = true, tgt = "Infurnus" },
        { 1030651, 0.6932, 0.6178, "무너진 벽 틈으로", "Through the broken wall", step = "go", easy = true, tgt = "Infurnus" },
        { 1030651, 0.6771, 0.4946, "굴 따라 쭉 · 마지막 무리 조심", "Through the tunnel, the last pack is rough", step = "go", easy = true, tgt = "Plunder" },
        { 1030651, 0.5149, 0.4669, "다리 건너 북쪽 끝까지", "Over the bridge, north to the end", step = "go", easy = true, tgt = "Durgen Dirgehammer" },
        { 1030651, 0.4850, 0.7821, "계단 (옆 복도)", "Stairs to the side passage", below = true }, { 1030651, 0.4596, 0.6320, "계단", "Stairs", above = true }, { 1030651, 0.5698, 0.6281, "계단", "Stairs", below = true }, { 1030651, 0.5149, 0.7463, "정면 문 (잠김)", "Front door (locked)", door = true }, { 1030651, 0.5149, 0.6023, "3번 뒤 문", "Door behind Plunder", door = true }, { 1030651, 0.6934, 0.6119, "무너진 벽", "Broken wall" }, { 1030651, 0.5149, 0.4074, "다리", "Bridge" } },
    deadmines = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 291, 0.3011, 0.4364, "첫 갈림길에서 오른쪽", "Right at the first fork", step = "go", easy = true, tgt = "Rhahk'Zor" },
        { 291, 0.4138, 0.6021, "라크조르 뒤 문으로", "Through the door behind Rhahk'Zor", step = "go", easy = true, tgt = "Miner Johnson" },
        { 291, 0.4660, 0.5923, "오른쪽 굴 · 고블린은 한 마리씩", "Right. Pull the goblins one by one", step = "go", easy = true, tgt = "Sneed's Shredder" },
        { 291, 0.5552, 0.8729, "스니드 뒤 문으로", "Through the door behind Sneed", step = "go", easy = true, tgt = "Gilnid" },
        { 291, 0.6500, 0.9046, "왼쪽으로 꺾어 제련소로", "Left, to the foundry", step = "go", easy = true, tgt = "Gilnid" },
        { 291, 0.6140, 0.7715, "왼쪽 벽 붙어 비탈 내려가기", "Hug the left side down the ramp", step = "go", easy = true, tgt = "Gilnid" },
        { 292, 0.2407, 0.5491, "화약으로 대포 쏴 철문 열기", "Gunpowder in the cannon, open the door", step = "go", easy = true, tgt = "Mr. Smite" },
        { 292, 0.3764, 0.4871, "부두 다리 건너 배로", "Along the dock to the ship", step = "go", easy = true, tgt = "Mr. Smite" },
        { 292, 0.5456, 0.5271, "경사로 타고 배 위층으로", "Up the ramps to the top deck", step = "go", easy = true, tgt = "Captain Greenskin" },
        { 291, 0.4267, 0.6017, "라크조르 뒤 문", "Door behind Rhahk'Zor", door = true }, { 291, 0.5483, 0.8699, "스니드 뒤 문", "Door behind Sneed", door = true }, { 292, 0.2757, 0.5087, "철문 (대포)", "Iron door (cannon)", door = true }, { 292, 0.5461, 0.5628, "경사로", "Ramp", below = true } },
    excavationsite = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 1029981, 0.7278, 0.1980, "비탈 따라 호수로 내려가기", "Down the slope to the lake", step = "go", easy = true, tgt = "Saltspine" },
        { 1029981, 0.5991, 0.2984, "악어는 마른 땅으로 끌기", "Drag the crocs onto dry land", step = "go", easy = true, tgt = "Saltspine" },
        { 1029981, 0.4040, 0.4666, "풀숲에 숨은 랩터 조심", "Raptors hide in the tall grass", step = "go", easy = true, tgt = "Shadetooth" },
        { 1029981, 0.2205, 0.4879, "길 따라 서쪽으로 쭉", "West along the path", step = "go", easy = true, tgt = "Relic Guardian" },
        { 1029981, 0.0937, 0.5075, "왼쪽으로 돌아 남쪽 길로", "Left, onto the south path", step = "go", easy = true, tgt = "Relic Guardian" },
        { 1029981, 0.3076, 0.6801, "기둥 등지고 · 판 누르면 깨어나요", "Back to a pillar. The panel wakes him", step = "go", easy = true, tgt = "Relic Guardian" },
        { 1029981, 0.6930, 0.2203, "호수로 내려가는 비탈", "Slope down to the lake" }, { 1029981, 0.0811, 0.3734, "고원 공포 (선택)", "Highland Horror (optional)" }, { 1029981, 0.0794, 0.4966, "잃어버린 발굴 현장", "Lost Dig Site", below = true } },
    blackfathom = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 221, 0.4807, 0.4374, "굴 끝 물가로 · 큰 섬에 거북", "Out to the water, turtle on the big island", step = "go", easy = true, tgt = "Ghamoo-ra" },
        { 221, 0.2759, 0.5144, "물속 굴 밑으로 헤엄치기", "Swim under the cave", step = "go", easy = true, tgt = "Lady Sarevess" },
        { 221, 0.1701, 0.4421, "왔던 물길로 되돌아가기", "Back the way you swam", step = "go", easy = true, tgt = "Gelihast" },
        { 221, 0.2880, 0.7044, "물 건너 남쪽 굴로", "Across the water, the south tunnel", step = "go", easy = true, tgt = "Gelihast" },
        { 221, 0.3830, 0.9174, "굴 따라 쭉 · 숨은 적 조심", "Follow the tunnel, mind the hidden mobs", step = "go", easy = true, tgt = "Gelihast" },
        { 221, 0.5729, 0.7026, "멀록 방 · 밖으로 당기기", "Murloc room, pull them out", step = "go", easy = true, tgt = "Gelihast" },
        { 221, 0.5696, 0.6750, "나와서 동쪽 복도로", "Out, then the east hallway", step = "go", easy = true, tgt = "Lorgus Jett" },
        { 222, 0.3920, 0.3513, "로구스는 자리가 여러 곳이에요", "Lorgus can be in several spots", step = "go", easy = true, tgt = "Lorgus Jett" },
        { 222, 0.3024, 0.6322, "계단 위에서 아래 적 당기기", "Pull the maze mobs from the stairs", step = "go", easy = true, tgt = "Old Serra'kis" },
        { 222, 0.4097, 0.7168, "단상 비우고 물로 뛰어들기", "Clear the platform, then dive", step = "go", easy = true, tgt = "Old Serra'kis" },
        { 222, 0.4749, 0.8111, "입구에서 한 무리씩 당기기", "Pull from the doorway", step = "go", easy = true, tgt = "Twilight Lord Kelris" },
        { 222, 0.5406, 0.8041, "화로 넷을 하나씩 켜면 문 열림", "Light the four braziers one at a time", step = "go", easy = true, tgt = "Aku'mai" },
        { 222, 0.6808, 0.8621, "물길 따라 · 거북은 둘씩", "Along the water, turtles in pairs", step = "go", easy = true, tgt = "Aku'mai" },
        { 221, 0.2046, 0.7458, "은빛경비병 타엘리드 (퀘스트)", "Argent Guard Thaelrid (quest)", below = true }, { 222, 0.3268, 0.6588, "계단", "Stairs", below = true }, { 222, 0.5575, 0.8131, "닫힌 문 (화로 넷에 불 붙이기)", "Door: light the four braziers", door = true } },
    gnomeregan = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 228, 0.5472, 0.6459, "작업장 열쇠로 문 열기", "Open the door with the Workshop Key", step = "go", easy = true, tgt = "Crowd Pummeler 9-60", only = "back" },
        { 226, 0.5901, 0.4007, "뛰지 말고 위층 길로", "Stay on the upper walkway", step = "go", easy = true, tgt = "Grubbis" },
        { 226, 0.5767, 0.6230, "왼쪽 통로 끝 굴까지", "Left passage to the caves", step = "go", easy = true, tgt = "Grubbis" },
        { 226, 0.7308, 0.6957, "에미에게 말 걸면 시작 · 굴 입구 조심", "Talk to Emi. Keep off the cave mouths", step = "go", easy = true, tgt = "Grubbis" },
        { 226, 0.6343, 0.6983, "왔던 길로 되돌아가기", "Back the way you came", step = "go", easy = true, tgt = "Viscous Fallout" },
        { 226, 0.5765, 0.5502, "아래 톱니바퀴 위로 내려앉기", "Land on the cogwheel below", step = "go", easy = true, tgt = "Viscous Fallout" },
        { 227, 0.5709, 0.4783, "갈라지면 왼쪽 높은 길로", "Keep to the high left path", step = "go", easy = true, tgt = "Electrocutioner 6000" },
        { 227, 0.4909, 0.6866, "경보 로봇이 보이면 먼저", "Kill the alarm bots first", step = "go", easy = true, tgt = "Electrocutioner 6000" },
        { 227, 0.4286, 0.6882, "왼쪽 · 고리 남쪽으로 돌기", "Left, around the south side of the ring", step = "go", easy = true, tgt = "Electrocutioner 6000" },
        { 227, 0.1429, 0.6430, "비탈 올라 가운데 단상으로", "Up the ramp to the platform", step = "go", easy = true, tgt = "Electrocutioner 6000" },
        { 228, 0.3607, 0.8528, "왼쪽으로 돌아 압축기에게", "Left, around to the pummeler", step = "go", easy = true, tgt = "Crowd Pummeler 9-60" },
        { 228, 0.5132, 0.8561, "북쪽 승강기로", "North to the elevator", step = "go", easy = true, tgt = "Mekgineer Thermaplugg" },
        { 229, 0.6283, 0.8643, "남서쪽 통로로", "The south-west passage", step = "go", easy = true, tgt = "Mekgineer Thermaplugg" },
        { 229, 0.4550, 0.7347, "갈림길에서 왼쪽", "Left at the fork", step = "go", easy = true, tgt = "Mekgineer Thermaplugg" },
        { 229, 0.3101, 0.6475, "왼쪽 벽 붙어 쭉 · 지뢰 조심", "Hug the left wall, mind the mines", step = "go", easy = true, tgt = "Mekgineer Thermaplugg" },
        { 229, 0.2819, 0.5152, "문 밖으로 끌어와서 잡기", "Pull them out of the door", step = "go", easy = true, tgt = "Mekgineer Thermaplugg" },
        { 227, 0.1298, 0.6609, "고리 남쪽으로 되돌아가기", "Back around the south side", step = "go", easy = true, tgt = "Crowd Pummeler 9-60" },
        { 227, 0.3364, 0.8753, "5시 쪽 문으로 나가기", "Out by the south-east door", step = "go", easy = true, tgt = "Crowd Pummeler 9-60" },
        { 228, 0.3655, 0.5700, "내려와서 왼쪽 통로로", "Down, then the left passage", step = "go", easy = true, tgt = "Crowd Pummeler 9-60" },
        { 228, 0.3460, 0.4302, "오르막", "Uphill" }, { 228, 0.5596, 0.6281, "잠긴 문 (작업장 열쇠)", "Locked door (Workshop Key)", door = true }, { 228, 0.8621, 0.4801, "뒤쪽 입구", "Back entrance" } },
    dalaran = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 1029592, 0.5963, 0.3549, "갈림길에서 곧장 끝 방으로", "Straight on at the fork, the last room", step = "go", easy = true, tgt = "Lyn the Ignored", only = "lyn" },
        { 1029592, 0.5918, 0.3640, "되돌아와 왼쪽 · 지상으로", "Back, then left to the surface", step = "go", easy = true, tgt = "Arcane Anomaly", only = "lyn" },
        { 1029592, 0.5696, 0.6026, "왼쪽 하수관으로", "Left, into the pipe", step = "go", easy = true, tgt = "Atrexis the Grave Knight" },
        { 1029592, 0.6201, 0.5409, "해골 부르는 강령술사 먼저", "Kill the necromancers first", step = "go", easy = true, tgt = "Atrexis the Grave Knight" },
        { 1029592, 0.5767, 0.4395, "방 뒤쪽 하수관으로", "The pipe at the back of the room", step = "go", easy = true, tgt = "Arcane Anomaly" },
        { 1029592, 0.5899, 0.3661, "갈림길에서 오른쪽 · 지상으로", "Right at the fork, to the surface", step = "go", easy = true, tgt = "Arcane Anomaly", no = "lyn" },
        { 1029591, 0.5453, 0.7130, "동쪽 둥근 광장으로", "East to the round plaza", step = "go", easy = true, tgt = "Arcane Anomaly" },
        { 1029591, 0.4816, 0.6374, "왼쪽 · 보라색 요새 앞뜰로", "Left, the yard of the Violet Hold", step = "go", easy = true, tgt = "Mana Devourer" },
        { 1029591, 0.4824, 0.6184, "가운데 사람에게 말 걸어 장벽 열기", "Talk to the guard to open the barrier", step = "go", easy = true, tgt = "Fel Ancient" },
        { 1029591, 0.5570, 0.4815, "북쪽 상점가로", "North to the trainers", step = "go", easy = true, tgt = "Unstable Sentinel" },
        { 1029591, 0.6107, 0.4986, "돌아서 은행 앞 나무로", "Around to the tree by the bank", step = "go", easy = true, tgt = "Mana Elemental" },
        { 1029591, 0.5917, 0.5158, "길 따라 서쪽 성채로", "West along the road to the citadel", step = "go", easy = true, tgt = "Shade of the Archmage" },
        { 1029591, 0.5096, 0.3476, "성채 계단 · 모데라에게 말 걸기", "Citadel steps, talk to Modera", step = "go", easy = true, tgt = "Shade of the Archmage" },
        { 1029591, 0.5158, 0.2556, "차원문 열리면 바로 들어가기", "Go in as soon as the portal opens", step = "go", easy = true, tgt = "Shade of the Archmage" },
        { 1029592, 0.5914, 0.3648, "갈림길", "Fork", below = true }, { 1029591, 0.5006, 0.5913, "장벽", "Barrier", door = true }, { 1029591, 0.5106, 0.3643, "성채 계단", "Citadel steps" }, { 1029591, 0.5165, 0.2438, "차원문 (모데라에게 말 걸기)", "Portal (talk to Modera)", door = true } },
    stockade = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 225, 0.4999, 0.6205, "계단 내려가 복도로", "Down the stairs to the hall", step = "go", easy = true, tgt = "Targorr the Dread" },
        { 225, 0.4999, 0.3547, "타고르는 방이 바뀌어요", "Targorr can be in other cells", step = "go", easy = true, tgt = "Targorr the Dread" },
        { 225, 0.4898, 0.3621, "오른쪽(서쪽) 계단으로", "Right, the west stairs", step = "go", easy = true, tgt = "Dextren Ward" },
        { 225, 0.3177, 0.3283, "동쪽으로 되돌아 쭉", "Back, straight east", step = "go", easy = true, tgt = "Kam Deepfury" },
        { 225, 0.6789, 0.3675, "왼쪽 방 안으로", "Into the cell on the left", step = "go", easy = true, tgt = "Kam Deepfury" },
        { 225, 0.6839, 0.3732, "나와서 동쪽 끝 방으로", "Out, to the far east room", step = "go", easy = true, tgt = "Hamhock" },
        { 225, 0.4999, 0.6090, "내려가는 계단", "Stairs down" }, { 225, 0.4392, 0.3630, "서쪽 계단", "West stairs, down", below = true }, { 225, 0.5594, 0.3630, "동쪽 계단", "East stairs, down", below = true }, { 225, 0.4283, 0.4354, "타고르가 있을 수 있는 방", "Targorr can be here", below = true }, { 225, 0.5745, 0.5557, "타고르가 있을 수 있는 방", "Targorr can be here", below = true } },
    razorfenkraul = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 301, 0.6245, 0.7223, "오른쪽 오르막길로", "Right, uphill", step = "go", easy = true, tgt = "Death Speaker Jargba" },
        { 301, 0.8220, 0.5814, "오르막 끝까지 쭉", "Up to the top", step = "go", easy = true, tgt = "Death Speaker Jargba" },
        { 301, 0.7215, 0.3361, "왼쪽으로 돌아 반대쪽 언덕", "Left, around to the other hill", step = "go", easy = true, tgt = "Aggem Thorncurse" },
        { 301, 0.7173, 0.4031, "북서쪽 길 따라 쭉", "North-west along the path", step = "go", easy = true, tgt = "Overlord Ramtusk" },
        { 301, 0.4821, 0.4495, "왼쪽 · 작은 다리 건너기", "Left, over the small bridge", step = "go", easy = true, tgt = "Roogug" },
        { 301, 0.3495, 0.5047, "서쪽 긴 다리 건너기", "West, over the long bridge", step = "go", easy = true, tgt = "Agathelos the Raging" },
        { 301, 0.0714, 0.5817, "봉인 지키는 적부터 잡기", "Kill the ones holding the seal", step = "go", easy = true, tgt = "Agathelos the Raging" },
        { 301, 0.0981, 0.4771, "박쥐 굴 · 희귀 몹만 보고 나오기", "Bat cave: check for the rare, then back out", step = "go", easy = true, tgt = "Charlga Razorflank" },
        { 301, 0.1026, 0.2860, "오른쪽으로 돌아 차를가에게", "Right, back to Charlga", step = "go", easy = true, tgt = "Charlga Razorflank" },
        { 301, 0.6071, 0.7276, "닫힌 문 (옛 루구그 길)", "Closed gate (old Roogug path)", door = true }, { 301, 0.7113, 0.6750, "오르막", "Uphill" }, { 301, 0.4542, 0.4969, "작은 다리", "Small bridge" }, { 301, 0.2836, 0.4822, "긴 다리", "Long bridge" }, { 301, 0.0536, 0.6140, "아가테로스 봉인", "Agathelos seal", door = true }, { 301, 0.2448, 0.3146, "뛰어내리는 곳", "Jump down here" }, { 301, 0.0848, 0.2926, "희귀 박쥐", "Rare bat", below = true }, { 301, 0.3513, 0.3205, "윌릭스 (호위 퀘스트)", "Willix (escort quest)" } },
    sm_graveyard = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 302, 0.7580, 0.7516, "복도 따라 쭉", "Along the corridor", step = "go", easy = true, tgt = "Interrogator Vishas" },
        { 302, 0.6397, 0.5689, "왼쪽으로 나가 묘지로", "Left, out to the graveyard", step = "go", easy = true, tgt = "Bloodmage Thalnos" },
        { 302, 0.4304, 0.5629, "묘지 길 따라 지하 무덤으로", "Down the path into the crypt", step = "go", easy = true, tgt = "Bloodmage Thalnos" },
        { 302, 0.2758, 0.5631, "지하 무덤 계단", "Crypt stairs, down", door = true } },
    sm_library = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 303, 0.2211, 0.4963, "안뜰로 나가기", "Out to the courtyard", step = "go", easy = true, tgt = "Houndmaster Loksey" },
        { 303, 0.3071, 0.7233, "오른쪽 작은 방으로", "Right, into the small room", step = "go", easy = true, tgt = "Houndmaster Loksey" },
        { 303, 0.3161, 0.7063, "나와서 오른쪽 계단으로", "Out, right, to the stairs", step = "go", easy = true, tgt = "Arcanist Doan" },
        { 303, 0.5177, 0.3960, "왼쪽 · 책장 있는 방으로", "Left, the book rooms", step = "go", easy = true, tgt = "Arcanist Doan" },
        { 303, 0.5262, 0.2021, "오른쪽 · 긴 책방 끝까지", "Right, to the end of the long hall", step = "go", easy = true, tgt = "Arcanist Doan" },
        { 303, 0.8305, 0.2182, "오른쪽 · 양탄자 따라 끝 방", "Right, along the carpet to the last room", step = "go", easy = true, tgt = "Arcanist Doan" },
        { 303, 0.4184, 0.6215, "계단", "Stairs" }, { 303, 0.8326, 0.8284, "붉은십자군 열쇠 상자", "Scarlet Key strongbox" }, { 303, 0.8326, 0.5541, "폭발 때 숨는 기둥", "Pillars to hide behind" } },
    drownedcity = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 1029701, 0.7831, 0.4603, "바위 굴 따라 쭉", "Follow the rocky tunnel", step = "go", easy = true, tgt = "Zul'Alai" },
        { 1029701, 0.2924, 0.5420, "서쪽 끝까지 쭉", "West to the very end", step = "go", easy = true, tgt = "Min'loth the Serpent" },
        { 1029701, 0.6660, 0.5240, "오른쪽 · 북쪽 길로", "Right, take the north path", step = "go", easy = true, tgt = "Captain Dreadrise" },
        { 1029701, 0.6212, 0.4294, "왼쪽 길로 쭉", "Left, then straight on", step = "go", easy = true, tgt = "Captain Dreadrise" },
        { 1029701, 0.5677, 0.3789, "구슬 켜고 남쪽으로", "Use the orb, then go south", step = "go", easy = true, tgt = "Var'Taka" },
        { 1029701, 0.6153, 0.5078, "큰 웅덩이 옆길로 쭉", "Along the big pool", step = "go", easy = true, tgt = "Var'Taka" },
        { 1029701, 0.5668, 0.6374, "왼쪽 통로로", "Left, into the passage", step = "go", easy = true, tgt = "Var'Taka" },
        { 1029701, 0.5502, 0.7279, "오른쪽 안쪽 방으로", "Right, into the inner room", step = "go", easy = true, tgt = "Var'Taka" },
        { 1029701, 0.5225, 0.7288, "두 번째 구슬을 켜면 장벽이 사라져요", "The second orb drops the barrier", step = "go", easy = true, tgt = "Deathless Guardians", no = "deep" },
        { 1029701, 0.5601, 0.6468, "통로 나와 왼쪽으로", "Out of the passage, then left", step = "go", easy = true, tgt = "Deathless Guardians" },
        { 1029701, 0.5225, 0.7288, "두 번째 구슬 켜고 웅덩이로", "Use the second orb, go to the pool", step = "go", easy = true, tgt = "Primeval Elemental" },
        { 1029701, 0.4219, 0.5161, "왼쪽 · 장벽 지나 안쪽으로", "Left, past the barrier", step = "go", easy = true, tgt = "Deathless Guardians" },
        { 1029701, 0.3685, 0.5151, "제단 옆 적을 잡으면 시작", "Kill the mobs by the altar to start", step = "go", easy = true, tgt = "Deathless Guardians" },
        { 1029701, 0.5916, 0.6682, "계단", "Stairs" }, { 1029701, 0.6205, 0.6153, "계단", "Stairs" }, { 1029701, 0.3930, 0.5171, "장벽 (진주 두 개)", "Barrier (two pearls)", door = true }, { 1029702, 0.6719, 0.5578, "물속 · 숨 물약", "Underwater · water breathing", below = true } },
    kroldok = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 1030391, 0.2144, 0.7315, "갈림길에서 오른쪽", "Right at the fork", step = "go", easy = true, tgt = "Slavecrusher Grox" },
        { 1030391, 0.2955, 0.6966, "되돌아와 곧장 앞으로", "Back, then straight on", step = "go", easy = true, tgt = "Twilight Commander Zarmok" },
        { 1030391, 0.3007, 0.6116, "두 무리 중 하나만 당기기", "Two packs, pull only one", step = "go", easy = true, tgt = "Twilight Commander Zarmok" },
        { 1030391, 0.4361, 0.7444, "일꾼이 경보를 울리기 전에 잡기", "Kill the peons before they raise the alarm", step = "go", easy = true, tgt = "Handler Ashka" },
        { 1030391, 0.5899, 0.5843, "갈림길에서 오른쪽 우리로", "Right at the crossroads, to the pen", step = "go", easy = true, tgt = "Handler Ashka" },
        { 1030391, 0.6443, 0.5592, "우리 지나 대장간 쪽으로", "Through the pen toward the forge", step = "go", easy = true, tgt = "Nar'gurk" },
        { 1030391, 0.6768, 0.4955, "잠긴 문 · 열쇠 있으면 지름길", "Locked gate, a shortcut with the key", step = "go", easy = true, tgt = "Nar'gurk" },
        { 1030391, 0.4745, 0.5103, "길 따라 나르구르크까지", "Along the road to Nargurk", step = "go", easy = true, tgt = "Nar'gurk" },
        { 1030391, 0.4078, 0.5413, "되돌아 나와 동쪽 길로", "Back, then the east road", step = "go", easy = true, tgt = "Bossman Toof" },
        { 1030391, 0.5326, 0.5439, "나무다리 건너기", "Over the wooden bridge", step = "go", easy = true, tgt = "Bossman Toof" },
        { 1030391, 0.6297, 0.4015, "오르막 따라 끝까지", "Uphill to the end", step = "go", easy = true, tgt = "Overseer Mugg" },
        { 1030391, 0.6817, 0.2235, "경비 둘은 묶고 머그부터", "Hold the two guards, kill Mug", step = "go", easy = true, tgt = "Overseer Mugg" },
        { 1030391, 0.6041, 0.4198, "다리 앞을 지나 곧장", "Straight on past the bridge", step = "go", easy = true, tgt = "Nar'gurk" },
        { 1030391, 0.5683, 0.3968, "왼쪽 아랫길로", "Left, down the lower road", step = "go", easy = true, tgt = "Nar'gurk" },
        { 1030391, 0.4625, 0.7569, "자르모크를 잡으면 열리는 문", "Opens when Zarmok dies", door = true }, { 1030391, 0.6707, 0.4640, "지름길 문 (열쇠)", "Shortcut door (Compound Key)", door = true }, { 1030391, 0.5359, 0.5423, "나무다리", "Wooden bridge" }, { 1030391, 0.6438, 0.3750, "오르막", "Uphill" } },
    sm_armory = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 304, 0.6439, 0.8546, "안뜰 지나 맞은편 문으로", "Across the yard to the far door", step = "go", easy = true, tgt = "Herod" },
        { 304, 0.7167, 0.5721, "방을 지나 쭉 · 한 무리씩", "Through the rooms, one pack at a time", step = "go", easy = true, tgt = "Herod" },
        { 304, 0.7777, 0.3937, "왼쪽 방으로", "Left, into the next room", step = "go", easy = true, tgt = "Herod" },
        { 304, 0.6750, 0.2412, "오른쪽 · 긴 복도로", "Right, the long corridor", step = "go", easy = true, tgt = "Herod" },
        { 304, 0.7773, 0.1994, "왼쪽 문이 헤로드 방", "Herod is behind the left door", step = "go", easy = true, tgt = "Herod" },
        { 304, 0.7863, 0.1784, "헤로드의 방 문", "Door to Herod", door = true } },
    razorfendowns = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 300, 0.3284, 0.1892, "길 따라 안쪽으로 쭉", "Follow the path in", step = "go", easy = true, tgt = "Tuten'kash" },
        { 300, 0.4731, 0.2087, "오른쪽으로 돌아 아래로", "Right, around and down", step = "go", easy = true, tgt = "Tuten'kash" },
        { 300, 0.5560, 0.2966, "방 비우고 징 세 번 치기", "Clear the room, ring the gong three times", step = "go", easy = true, tgt = "Tuten'kash" },
        { 300, 0.6892, 0.4010, "갈림길에서 왼쪽", "Left at the fork", step = "go", easy = true, tgt = "Mordresh Fire Eye" },
        { 300, 0.7804, 0.2502, "오른쪽 비탈 위로", "Right, up the ramp", step = "go", easy = true, tgt = "Mordresh Fire Eye" },
        { 300, 0.8192, 0.3730, "해골 무리는 광역으로", "Skeletons, AoE them down", step = "go", easy = true, tgt = "Mordresh Fire Eye" },
        { 300, 0.7501, 0.4401, "다리 왼쪽 아래 틈으로 뛰어내리기", "Off the left of the bridge, into the gap", step = "go", easy = true, tgt = "Glutton" },
        { 300, 0.6232, 0.4999, "가시 굴 따라 쭉", "Through the thorn tunnel", step = "go", easy = true, tgt = "Glutton" },
        { 300, 0.3786, 0.4767, "넓은 곳에서 왼쪽으로 돌기", "In the open, circle left", step = "go", easy = true, tgt = "Glutton" },
        { 300, 0.4371, 0.7597, "나선길로 꼭대기까지", "Up the spiral to the top", step = "go", easy = true, tgt = "Amnennar the Coldbringer" },
        { 300, 0.5066, 0.5415, "소환사 먼저 잡기", "Kill the summoners first", step = "go", easy = true, tgt = "Amnennar the Coldbringer" },
        { 300, 0.5996, 0.3513, "징 세 번 치기", "Ring the gong three times", below = true }, { 300, 0.7764, 0.1567, "벨니스트라즈 (호위 퀘스트)", "Belnistrasz (escort quest)" }, { 300, 0.4801, 0.2007, "우상 (호위 퀘스트 끝)", "Idol (escort ends here)" }, { 300, 0.6394, 0.5075, "가시 굴 오르막", "Thorn tunnel, uphill" }, { 300, 0.4350, 0.7585, "소용돌이 오르막", "Spiral ramp up" } },
    sm_cathedral = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 305, 0.4927, 0.8644, "오른쪽 문으로 안뜰에", "Right, out to the garden", step = "go", easy = true, tgt = "High Inquisitor Fairbanks" },
        { 305, 0.5179, 0.6415, "분수 오른쪽 계단으로", "Stairs on the right of the fountain", step = "go", easy = true, tgt = "High Inquisitor Fairbanks" },
        { 305, 0.4901, 0.4626, "가운데 계단으로 대성당에", "Up the steps into the cathedral", step = "go", easy = true, tgt = "High Inquisitor Fairbanks" },
        { 305, 0.4865, 0.3139, "안쪽 무리부터 모두 비우기", "Clear the whole hall first", step = "go", easy = true, tgt = "High Inquisitor Fairbanks" },
        { 305, 0.5722, 0.2662, "오른쪽 벽 횃불을 당기면 문 열림", "Turn the torch on the right wall", step = "go", easy = true, tgt = "High Inquisitor Fairbanks" },
        { 305, 0.5662, 0.2937, "왔던 문으로 나가 제단으로", "Back out to the altar", step = "go", easy = true, tgt = "Scarlet Commander Mograine" },
        { 305, 0.5178, 0.6418, "계단", "Stairs" }, { 305, 0.4901, 0.4705, "계단", "Stairs" }, { 305, 0.4901, 0.4442, "대성당 문", "Cathedral door", door = true }, { 305, 0.5655, 0.2571, "횃불을 돌리면 열리는 문", "Turn the torch to open", door = true }, { 305, 0.4113, 0.2970, "이 방도 비우기", "Clear this wing too" } },
    uldaman = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 230, 0.5896, 0.7434, "길 따라 아래쪽으로", "Follow the path south", step = "go", easy = true, tgt = "The Lost Dwarves" },
        { 230, 0.5872, 0.8693, "흙굴로 들어가기", "Into the dirt tunnel", step = "go", easy = true, tgt = "The Lost Dwarves" },
        { 230, 0.5644, 0.8193, "왼쪽 레벨로쉬 방으로", "Left, into Revelosh's room", step = "go", easy = true, tgt = "Revelosh" },
        { 230, 0.4955, 0.7254, "왼쪽 계단으로", "Left, to the stairs", step = "go", easy = true, tgt = "Ironaya" },
        { 230, 0.3949, 0.7337, "지팡이를 모형에 꽂아 문 열기", "Use the staff on the model", step = "go", easy = true, tgt = "Ironaya" },
        { 230, 0.3969, 0.6464, "서쪽 흙굴로 쭉", "West through the dirt tunnel", step = "go", easy = true, tgt = "Obsidian Sentinel" },
        { 230, 0.3602, 0.5510, "북쪽 초록 바닥 방으로", "North, to the green hall", step = "go", easy = true, tgt = "Ancient Stone Keeper" },
        { 230, 0.4043, 0.3642, "왼쪽 흙굴로", "Left, the dirt tunnel", step = "go", easy = true, tgt = "Galgann Firehammer" },
        { 230, 0.3126, 0.3282, "왼쪽 · 북쪽 방으로", "Left, the north rooms", step = "go", easy = true, tgt = "Grimlok" },
        { 230, 0.3068, 0.2528, "되돌아 나와 동쪽 굴로", "Back out, the east tunnel", step = "go", easy = true, tgt = "Archaedas" },
        { 230, 0.4518, 0.2961, "왼쪽 계단으로 둥근 방에", "Left, stairs to the round hall", step = "go", easy = true, tgt = "Archaedas" },
        { 230, 0.4204, 0.1794, "제단 누르면 골렘 넷 · 폭발 조심", "The altar wakes four golems, they explode", step = "go", easy = true, tgt = "Archaedas" },
        { 231, 0.6961, 0.5799, "오른쪽 · 순찰 골렘 조심", "Right. Mind the patrols", step = "go", easy = true, tgt = "Archaedas" },
        { 230, 0.2982, 0.7015, "뒷문 입구", "Back entrance", door = true }, { 230, 0.3921, 0.7338, "지팡이로 여는 문", "Staff opens this door", door = true }, { 230, 0.4169, 0.1673, "제단 · 골렘 넷", "Altar · four golems" }, { 230, 0.4032, 0.1144, "골렘을 잡으면 열리는 문", "Opens after the golems", door = true }, { 230, 0.4960, 0.7249, "계단", "Stairs" }, { 230, 0.3056, 0.2530, "계단", "Stairs" }, { 230, 0.4511, 0.2902, "계단", "Stairs" }, { 231, 0.6795, 0.5234, "내리막길", "Ramp down" }, { 231, 0.5041, 0.3219, "노르간논의 원반", "Discs of Norgannon", below = true } },
    alcazprison = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 1029941, 0.3542, 0.3224, "들어가서 곧장 앞으로", "Straight ahead", step = "go", easy = true, tgt = "Tidemistress Ca'zass" },
        { 1029941, 0.3550, 0.3436, "갈림길에서 오른쪽", "Right at the crossing", step = "go", easy = true, tgt = "Overseer Wrex" },
        { 1029941, 0.6006, 0.3372, "옆방 적 먼저 비우기", "Clear the side rooms first", step = "go", easy = true, tgt = "Overseer Wrex" },
        { 1029941, 0.4460, 0.3363, "되돌아 북쪽으로 쭉", "Back, straight north", step = "go", easy = true, tgt = "Katerina the Cleaner" },
        { 1029941, 0.2436, 0.3514, "왼쪽 계단 · 심문관은 나중에", "Left stairs. Leave the Questioner for now", step = "go", easy = true, tgt = "Katerina the Cleaner" },
        { 1029942, 0.4980, 0.7020, "남쪽 큰 방으로", "South to the big room", step = "go", easy = true, tgt = "Blazeroar" },
        { 1029942, 0.4113, 0.7013, "되돌아 위층으로", "Back upstairs", step = "go", easy = true, tgt = "The Questioner" },
        { 1029941, 0.2445, 0.3069, "둥근 방 심문관 · 족쇄 열쇠", "The round room, he has the shackle key", step = "go", easy = true, tgt = "The Questioner" },
        { 1029941, 0.3045, 0.3372, "계단", "Stairs" }, { 1029941, 0.4075, 0.3363, "계단", "Stairs" } },
    zulfarrak = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 219, 0.5682, 0.5679, "바깥길 따라 북쪽으로", "North along the road", step = "go", easy = true, tgt = "Theka the Martyr" },
        { 219, 0.5921, 0.3970, "왼쪽 · 딱정벌레 있는 곳", "Left, to the scarabs", step = "go", easy = true, tgt = "Theka the Martyr" },
        { 219, 0.5860, 0.2605, "뒤쪽 오르막 구멍으로", "Up through the hole behind", step = "go", easy = true, tgt = "Antu'sul" },
        { 219, 0.5935, 0.2613, "되돌아 나와 서쪽으로", "Back out, then west", step = "go", easy = true, tgt = "Witch Doctor Zum'rah" },
        { 219, 0.4591, 0.1923, "무덤은 건드리지 않기", "Don't touch the graves", step = "go", easy = true, tgt = "Witch Doctor Zum'rah" },
        { 219, 0.4006, 0.2081, "왼쪽 벽 따라 피라미드까지", "Left wall to the pyramid", step = "go", easy = true, tgt = "Nekrum Gutchewer" },
        { 219, 0.3086, 0.1799, "계단 위 집행인을 잡으면 전투 시작", "Kill the executioner up top, the waves begin", step = "go", easy = true, tgt = "Nekrum Gutchewer" },
        { 219, 0.3333, 0.2440, "남쪽 연못으로", "South to the pool", step = "go", easy = true, tgt = "Hydromancer Velratha" },
        { 219, 0.3080, 0.4002, "징을 치면 나와요 (나무망치)", "Strike the gong (needs the mallet)", step = "go", easy = true, tgt = "Gahz'rilla" },
        { 219, 0.3424, 0.3434, "북쪽으로 되돌아가기", "Back north", step = "go", easy = true, tgt = "Chief Ukorz Sandscalp" },
        { 219, 0.3335, 0.2140, "오른쪽 · 위글리가 문을 폭파해요", "Right. Weegli blows the door", step = "go", easy = true, tgt = "Chief Ukorz Sandscalp" },
        { 219, 0.2295, 0.1750, "계단 전투 시작", "Stairs event", below = true }, { 219, 0.3550, 0.2195, "폭파되는 문", "Door Weegli blows up", door = true } },
    maraudon = {          -- 길 안내 (2027-01-02 한국어 · 영어 영상 공략과 맞춰)
        { 280, 0.5153, 0.5000, "왼쪽 · 못 옆길로 내려가기", "Left, down by the pool", step = "go", easy = true, tgt = "Lord Vyletongue", only = "purple" },
        { 280, 0.4750, 0.8420, "오른쪽 · 서쪽 길로", "Right, the west path", step = "go", easy = true, tgt = "Lord Vyletongue", only = "purple" },
        { 280, 0.3920, 0.7957, "북쪽 위 · 바일텅에게", "North, up to Vyletongue", step = "go", easy = true, tgt = "Lord Vyletongue", only = "purple" },
        { 280, 0.4316, 0.3826, "못 둘레로 빙 돌아가기", "Around the pools", step = "go", easy = true, tgt = "Noxxion" },
        { 280, 0.5060, 0.3308, "왼쪽 · 주황 굴로", "Left, to the orange caves", step = "go", easy = true, tgt = "Noxxion" },
        { 280, 0.3624, 0.2063, "남쪽 굴로 내려가기", "Down the south tunnel", step = "go", easy = true, tgt = "Razorlash" },
        { 280, 0.3191, 0.3925, "오른쪽 · 식물 지대 끝까지", "Right, through the plants", step = "go", easy = true, tgt = "Razorlash" },
        { 280, 0.2103, 0.3813, "되돌아 동쪽으로", "Back east", step = "go", easy = true, tgt = "Lord Vyletongue" },
        { 280, 0.3673, 0.6551, "호숫가 따라 남쪽으로", "South along the lake", step = "go", easy = true, tgt = "Lord Vyletongue" },
        { 280, 0.3002, 0.8859, "왼쪽 · 바일텅에게", "Left, to Vyletongue", step = "go", easy = true, tgt = "Lord Vyletongue" },
        { 280, 0.3323, 0.7685, "왔던 길로 물가까지", "Back to the water", step = "go", easy = true, tgt = "Celebras the Cursed" },
        { 280, 0.2365, 0.7026, "물 건너 서쪽 끝으로", "Across the water, west", step = "go", easy = true, tgt = "Celebras the Cursed" },
        { 281, 0.2801, 0.3546, "폭포에서 뛰어내리기 · 소환수는 넣기", "Jump the falls, dismiss pets", step = "go", easy = true, tgt = "Landslide" },
        { 281, 0.3113, 0.5863, "남동쪽 굴로", "The south-east tunnel", step = "go", easy = true, tgt = "Landslide" },
        { 281, 0.3687, 0.5766, "오르막 길 따라 끝까지", "Up the path to the end", step = "go", easy = true, tgt = "Landslide" },
        { 281, 0.3692, 0.5550, "되돌아 내려가기", "Back down", step = "go", easy = true, tgt = "Tinkerer Gizlock" },
        { 281, 0.4031, 0.6357, "왼쪽 · 북동쪽 굴로", "Left, the north-east tunnel", step = "go", easy = true, tgt = "Tinkerer Gizlock", no = "princess" },
        { 281, 0.4695, 0.6407, "왼쪽 · 남쪽 굴로", "Left, the south tunnel", step = "go", easy = true, tgt = "Princess Theradras" },
        { 281, 0.3665, 0.7951, "아래로 뛰어내려 공주에게", "Jump down to the Princess", step = "go", easy = true, tgt = "Princess Theradras" },
        { 281, 0.3246, 0.7859, "돌다리 가운데 물속으로", "Into the water by the stone bridge", step = "go", easy = true, tgt = "Rotgrip" },
        { 280, 0.6213, 0.2769, "주황색 입구", "Orange entrance", door = true }, { 280, 0.7859, 0.6872, "보라색 입구", "Purple entrance", door = true }, { 281, 0.2804, 0.3697, "뛰어내리는 폭포", "Jump down the falls" }, { 281, 0.2921, 0.4150, "차원문 도착", "Scepter portal", door = true }, { 281, 0.3794, 0.8034, "뛰어내리는 곳", "Jump down" } },
    sunkentemple = { { 220001, 0.5562, 0.0835, "용이 있는 층으로 가는 계단", "Stairs to the dragon level" }, { 220001, 0.4103, 0.0931, "구덩이로 가는 계단", "Stairs to the pit" }, { 220003, 0.5007, 0.5921, "석상 1", "Statue 1" }, { 220003, 0.5029, 0.3330, "석상 2", "Statue 2" }, { 220003, 0.4304, 0.5185, "석상 3", "Statue 3", below = true }, { 220003, 0.5732, 0.5185, "석상 4", "Statue 4" }, { 220003, 0.4304, 0.4002, "석상 5", "Statue 5" }, { 220003, 0.5732, 0.3970, "석상 6", "Statue 6" } },
    diremaul_east = {
        { 239, 0.1140, 0.3720, "푸실린에게 말 걸고 따라가기", "Talk to Pusillin and follow him", step = "go", easy = true, tgt = "Pusillin" },
        { 239, 0.3220, 0.2770, "동북쪽 통로로 · 계속 말 걸기", "North-east passage, keep talking to him", step = "go", easy = true, tgt = "Pusillin" },
        { 239, 0.5200, 0.2630, "옆 작은 입구는 지나치기", "Skip the small side entrance", step = "go", easy = true, tgt = "Pusillin" },
        { 239, 0.6870, 0.3920, "비탈 위에서 전투 · 열쇠 줍기", "Fight up the ramp, loot the key", step = "go", easy = true, tgt = "Pusillin" },
        { 239, 0.4550, 0.2670, "돌아가다 왼쪽 작은 입구로", "On the way back, small entrance left", step = "go", easy = true, tgt = "Lethtendris" },
        { 239, 0.3970, 0.4250, "가운데로 가면 덜 싸워요", "Go through the middle, fewer fights", step = "go", easy = true, tgt = "Lethtendris" },
        { 239, 0.4410, 0.6690, "비탈 올라가면 보스", "Up the ramp to the boss", step = "go", easy = true, tgt = "Lethtendris" },
        { 239, 0.4410, 0.6500, "비탈 내려가 왼쪽 통로", "Down the ramp, left passage", step = "go", easy = true, tgt = "Hydrospawn" },
        { 240, 0.5760, 0.8000, "오른쪽 벽 몹만 잡으며 가기", "Only clear along the right wall", step = "go", easy = true, tgt = "Hydrospawn" },
        { 240, 0.5780, 0.5440, "북쪽 작은 통로로 올라가기", "Up the small passage to the north", step = "go", easy = true, tgt = "Zevrim Thornhoof" },
        { 240, 0.5020, 0.9050, "정원으로 나가기", "Out into the garden", step = "go", easy = true, tgt = "Alzzin the Wildshaper" },
        { 240, 0.4180, 0.8060, "큰 나무 무쇠껍질에게 말 걸기", "Talk to the big tree, Ironbark", step = "go", easy = true, tgt = "Alzzin the Wildshaper" },
        { 240, 0.3960, 0.6020, "무쇠껍질이 연 문으로 들어가기", "Through the door Ironbark opens", step = "go", easy = true, tgt = "Alzzin the Wildshaper" },
        { 240, 0.4890, 0.2640, "난간 타고 빙 돌아 내려가기", "Follow the ledge around and down", step = "go", easy = true, tgt = "Alzzin the Wildshaper" },
        { 240, 0.6550, 0.2830, "보스 앞 세 무리부터 정리", "Clear the three packs first", step = "go", easy = true, tgt = "Alzzin the Wildshaper" },
        { 239, 0.2859, 0.849, "남쪽 입구", "South entrance" }, { 239, 0.9214, 0.4545, "동쪽 입구", "East entrance" },
        { 240, 0.4022, 0.4907, "늙은 무쇠껍질이 여는 문", "Door Ironbark opens", door = true }, { 240, 0.2699, 0.5694, "나가는 곳", "Way out" } },
    shapersterrace = { { 1030011, 0.0558, 0.4480, "서쪽 문", "Western Gates", door = true } },
}
-- 길이 여러 번 지나가는 넓은 들판: 이름이 떠도 가운데로 옮기지 않아요 (구체자의 정원)
ns.DungeonWide = { ["진균의 숲"] = true, ["검은아귀 소굴"] = true, ["암흑의 광야"] = true, ["미명 동굴"] = true, ["보르다나르 감옥"] = true, ["썩은포자 동굴"] = true, ["악의 동굴"] = true, ["맹독 폭포"] = true, ["대지노래 폭포"] = true, ["재타르의 무덤"] = true, ["저주받은 자의 전당"] = true, ["뱀의 전당"] = true, ["희생의 구덩이"] = true, ["검은아귀 숲"] = true, ["해골주둥이의 숲"] = true, ["신록의 평원"] = true, ["교감의 길"] = true }
-- 층이 바뀌지만 계단이 아니라 방 문인 자리 (직접 가 본 곳만) · [층] = { x, y, ... }
ns.DungeonDoors = {
    [280] = { 0.1539, 0.5934 }, [281] = { 0.2942, 0.0588 },     -- 마라우돈: 두 층은 물길로 바로 이어져요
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
    local o = Take(v, "stair", function()
        local f = CreateFrame("Frame", nil, v.pins); f:EnableMouse(false)
        f.rim = f:CreateTexture(nil, "BACKGROUND"); f.rim:SetAllPoints()
        f.bg = f:CreateTexture(nil, "BORDER"); f.bg:SetColorTexture(0.07, 0.11, 0.1, 1); f.bg:SetPoint("TOPLEFT", 1.5, -1.5); f.bg:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
        f.st = {}
        for i = 1, 3 do f.st[i] = f:CreateTexture(nil, "ARTWORK") end
        f.door = f:CreateTexture(nil, "ARTWORK"); f.door:SetTexture("Interface\\AddOns\\LeelMap\\media\\med_door"); f.door:SetPoint("TOPLEFT", 2, -2); f.door:SetPoint("BOTTOMRIGHT", -2, 2)
        f.kind = f:CreateTexture(nil, "ARTWORK"); f.kind:SetPoint("TOPLEFT", 3, -3); f.kind:SetPoint("BOTTOMRIGHT", -3, 3)
        f.fs = f:CreateFontString(nil, "OVERLAY")
        f.no = f:CreateFontString(nil, "OVERLAY"); f.no:SetPoint("CENTER", 0, 0); f.no:SetTextColor(1, 1, 1)
        return f
    end)
    o.rim:SetAlpha(1); o.bg:SetAlpha(1)
    return o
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
    plan.gates, plan.gatesAt, plan.gatesDoor = l, math.floor(S.at or 0), S.door
    return l
end
-- 그 너머가 어디인지: "2층 · 동쪽 주둔지" (직접 적어 둔 이름 → 가까운 방 이름 → 층 이름)
local GATENAME = {
    [1030521] = { { 0.4144, 0.5005, "보르다나르 감옥", "Vor'danaar Prison" } },
    [1030522] = { { 0.0808, 0.6588, "미명 동굴", "Shimmering Cavern" } },
    [1029811] = { { 0.4152, 0.2340, "아랫숲 구멍", "Hole to the Undergrove" }, { 0.2716, 0.3958, "뿌리의 나선로 · 나선 계단", "Rootspire, spiral stairs" } },
    [1029812] = { { 0.1666, 0.1787, "산 위로 날아오르기", "Fly back up" } },
    [1029813] = { { 0.6418, 0.4252, "나선 계단", "Spiral stairs" }, { 0.2801, 0.2697, "꿈의 정점 차원문", "Portal to the Dream Summit" } },
    [1029814] = { { 0.2995, 0.4495, "돌아가는 차원문", "Portal back" } },
    [291] = { { 0.6019, 0.4863, "길니드 뒤 문 (철갑 동굴로)", "Door behind Gilnid (to Ironclad Cove)" } },
    [292] = { { 0.1134, 0.6349, "주물 공장 쪽 문", "Door to the Goblin Foundry" } },
    [221] = { { 0.6174, 0.7385, "달의 제단 폐허로 가는 굴", "Tunnel to Moonshrine Ruins" } },
    [222] = { { 0.3912, 0.3144, "겔리하스트 쪽 굴", "Back to Gelihast" }, { 0.4263, 0.7589, "물속으로 (잊혀진 웅덩이)", "Dive (Forgotten Pool)" } },
    [223] = { { 0.2707, 0.6509, "물 위로", "Back to the surface" } },
    [226] = { { 0.5791, 0.4934, "톱니바퀴 위로 뛰어내리기", "Jump down onto the gear" } },
    [227] = { { 0.2852, 0.7262, "단상에서 뛰어내리기", "Jump down from the platform" } },
    [228] = { { 0.4941, 0.713, "승강기", "Elevator" }, { 0.2471, 0.5320, "텔마플러그로 가는 통로", "Tunnel to Thermaplugg" } },
    [1029591] = { { 0.5231, 0.6487, "하수도 입구", "Sewer entrance" } },
    [1029592] = { { 0.6711, 0.4768, "도시로 올라가는 경사로", "Ramp up to the city" } },
    [1029701] = { { 0.5919, 0.8036, "물속으로 (보관소 웅덩이)", "Dive in (Archives pool)" } },
    [1029702] = { { 0.2911, 0.7767, "보관소로 올라가는 물길", "Back up to the Archives" } },
    [230] = { { 0.4633, 0.1099, "카즈고로스의 왕좌로 내려가는 길", "Way down to Khaz'goroth's Seat" } },
    [231] = { { 0.6484, 0.4076, "수호자의 전당으로 올라가는 길", "Way back up" } },
    [1029941] = { { 0.2430, 0.4222, "최고 보안 시설로 내려가는 계단", "Stairs down to Maximum Security" } },
    [1029942] = { { 0.2414, 0.4571, "위층으로 올라가는 계단", "Stairs back up" } },
    [280] = { { 0.1539, 0.5934, "셀레브라스 쪽 물길", "Water channel to Celebras" } },
    [281] = { { 0.2942, 0.0588, "맹독 폭포", "Poison Falls" } },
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
-- 층을 넘는 곳의 종류 (2026-12-31 「그림 + 이름」): stair 계단 · ramp 경사로 · jump 뛰어내리기 · lift 승강기 · door 문 · water 물길 · portal 차원문
--   { u, v, 종류 [, 이름, 영어] } · 두 끝 중 한쪽만 적으면 돼요 · 안 적으면 계단 (문은 ns.DungeonDoors) · 새 지도를 만들면 여기에 꼭 적기
ns.GATEKIND = {
    [1030521] = { { 0.4144, 0.5005, "bridge" } },          -- 지하 심굴: 동굴 위를 지나는 다리
    [1029811] = { { 0.4152, 0.2340, "fly", "구멍", "Hole" }, { 0.2716, 0.3958, "stair", "나선 계단", "Spiral stairs" } },          -- 하이잘 정상: 구멍은 날아서 오르내려요
    [1029813] = { { 0.2801, 0.2697, "portal" } },
    [310] = { { 0.3978, 0.3961, "door", "부엌 문", "Kitchen door" } },
    [312] = { { 0.5154, 0.8992, "stair", "나선 계단", "Spiral stairs" } },
    [313] = { { 0.3818, 0.6929, "ramp" } },
    [314] = { { 0.3818, 0.6929, "ramp" } },
    [291] = { { 0.6019, 0.4863, "door", "길니드 뒤 문", "Door behind Gilnid" } },
    [221] = { { 0.6174, 0.7385, "ramp", "굴", "Tunnel" } }, [222] = { { 0.4263, 0.7589, "water", "잠수", "Dive" }, { 0.4263, 0.8030, "water", "물 위로", "Surface" } },
    [226] = { { 0.5791, 0.4934, "jump" } }, [227] = { { 0.2852, 0.7262, "jump" }, { 0.4416, 0.8382, "ramp" } }, [228] = { { 0.4941, 0.7130, "lift" }, { 0.2471, 0.5320, "ramp", "통로", "Tunnel" } },
    [1029592] = { { 0.6711, 0.4768, "ramp" } }, [1029701] = { { 0.5919, 0.8036, "water" } }, [230] = { { 0.4633, 0.1099, "ramp" } },
    [280] = { { 0.1539, 0.5934, "water" } }, [220] = { { 0.4240, 0.4577, "jump" } },
    -- 그림에 층계 줄무늬가 없는 곳 = 경사로 (2026-12-31 확인 · 첨탑 하층 251 > 250 은 옆에 층계가 있어 계단)
    [252] = { { 0.477, 0.452, "jump" }, { 0.6153, 0.557, "jump", "깨진 바닥", "Broken floor" }, { 0.4980, 0.7379, "ramp" }, { 0.4590, 0.6413, "ramp" } }, [250] = { { 0.645, 0.7045, "ramp" } }, [251] = { { 0.5255, 0.669, "jump" } }, [253] = { { 0.479, 0.5165, "jump" } },
    [254] = { { 0.4268, 0.7438, "ramp" }, { 0.4062, 0.6032, "ramp" }, { 0.386, 0.61, "jump" } }, [243] = { { 0.5443, 0.6735, "ramp" }, { 0.4528, 0.8665, "jump", "창문", "Window" } }, [242] = { { 0.5477, 0.3332, "jump", "용암", "Lava" } }, [1029744] = { { 0.5240, 0.8641, "ramp" } },
    [1029743] = { { 0.2886, 0.7531, "jump" } }, [1029745] = { { 0.6475, 0.3158, "jump" } },
}
local KINDKO = { stair = { "계단", "Stairs" }, ramp = { "경사로", "Ramp" }, jump = { "뛰어내리기", "Jump down" }, lift = { "승강기", "Elevator" }, door = { "문", "Door" }, water = { "물길", "Water" }, portal = { "차원문", "Portal" }, bridge = { "다리", "Bridge" }, fly = { "날아서", "Fly" } }
function ns.GateKindName(k) return KINDKO[k] and KINDKO[k][1] end
function ns.GateKind(a, b)          -- 종류, 한글 이름, 영어 이름
    for _, e in ipairs({ a, b }) do
        for _, k in ipairs(e and ns.GATEKIND[e[1]] or {}) do
            if math.abs(k[1] - e[2]) < 0.02 and math.abs(k[2] - e[3]) < 0.03 then return k[3], k[4] or KINDKO[k[3]][1], k[5] or KINDKO[k[3]][2] end
        end
    end
    local d = ns.IsDungeonDoor(a[1], a[2], a[3]) or b and ns.IsDungeonDoor(b[1], b[2], b[3])
    local n = KINDKO[d and "door" or "stair"]
    return d and "door" or "stair", n[1], n[2]
end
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
    return door and nm .. " (" .. door .. ")" or nm
end
-- "안마당" → "안마당으로" · "굴" → "굴로"
local function Toward(ko, en, door)
    if not IsKo() and en and en ~= "" then return (door and door .. " · " or "") .. (T("%s 쪽으로")):format(en) end
    local a, b, c = ko:byte(-3, -1)
    local tail = "(으)로"
    if a and b and c and a >= 0xEA and a <= 0xED then
        local code = (a - 0xE0) * 4096 + (b - 0x80) * 64 + (c - 0x80) - 0xAC00
        if code >= 0 and code < 11172 then local j = code % 28; tail = (j == 0 or j == 8) and "로" or "으로" end
    end
    return (door or "계단") .. " · " .. ko .. tail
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
local STACKZ = { barrowdeeps = { 0.5, 1.2 }, hyjalsummit = { 0.95, 1.62, 2.1, 0.3 }, shadowfang = { 3.5, 2.95, 2.35, 1.9, 1.42, 0.96, 0.5 }, deadmines = { 0.5, 1.75 }, blackfathom = { 0.5, 1.2, 1.7 }, gnomeregan = { 0.5, 1.24, 1.9, 2.56 }, dalaran = { 0.5, 1.24 }, drownedcity = { 0.5, 1.22 }, uldaman = { 0.5, 1.37 }, maraudon = { 0.5, 0.76 }, sunkentemple = { 0.5, 1.17, 1.93 }, blackmawhold = { 0.5, 1.86, 1.42, 2.5, 2.95, 3.36 } }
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
    -- 마라우돈 모형
    [280] = { top = { "dmb_m1_top", 1139, 968, 1.69395, 0.00000, -229.53467, 0.00000, 1.47377, -12.38482, 10.777 },
              stack = { "dmb_m1_stack", 1044, 623, 1.34252, 0.50508, -281.86493, -0.30296, 0.80529, 149.74585, 14.811 } },
    [281] = { top = { "dmb_m2_top", 858, 1034, 1.78590, 0.00000, -191.27912, 0.00000, 1.55377, 9.22823, 10.761 },
              stack = { "dmb_m2_stack", 871, 579, 1.41540, 0.53249, -276.15007, -0.31941, 0.84900, 119.19078, 14.788 } },
    -- 줄파락 모형
    [219] = { top = { "dmb_z1_top", 974, 989, 1.89985, 0.00000, -339.93466, 0.00000, 1.65291, -65.41481, 12.422 },
              big = { "dmb_z1_big", 1060, 791, 1.83833, 0.47956, -371.80896, -0.36559, 1.40144, 96.35078, 16.306 } },
    -- 알카즈 감옥 모형
    [1029941] = { top = { "dmb_a1_top", 1012, 1018, 0.00000, -1.58403, 988.85092, 1.37814, 0.00000, -103.49129, 12.543 },
                  stack = { "dmb_a1_stack", 863, 598, 0.47230, -1.25541, 638.46354, 0.75304, 0.28330, -102.46423, 17.238 } },
    [1029942] = { top = { "dmb_a2_top", 712, 1017, 0.00000, -1.60806, 943.92807, 1.39905, 0.00000, -97.63528, 11.978 },
                  stack = { "dmb_a2_stack", 553, 628, 0.47947, -1.27446, 531.27936, 0.76446, 0.28760, -137.28525, 16.461 } },
    -- 울다만 모형
    [230] = { top = { "dmb_ul1_top", 879, 1021, 1.76136, 0.00000, -329.99350, 0.00000, 1.53242, -2.47729, 12.228 },
              stack = { "dmb_ul1_stack", 899, 554, 1.39596, 0.52518, -340.67527, -0.31502, 0.83734, 158.64516, 16.804 } },
    [231] = { top = { "dmb_ul2_top", 1088, 1014, 4.00918, 0.00000, -1817.01469, 0.00000, 3.48807, -640.59006, 13.783 },
              stack = { "dmb_ul2_stack", 1072, 559, 3.17744, 1.19540, -1705.96071, -0.71704, 1.90593, 45.74686, 18.941 } },
    -- 대성당 모형
    [305] = { top = { "dmb_smc1_top", 583, 1012, 2.01524, 0.00000, -703.35911, 0.00000, 1.75330, -114.12221, 12.112 },
              big = { "dmb_smc1_big", 739, 846, 1.94998, 0.50869, -823.65927, -0.38780, 1.48656, 107.64863, 15.899 } },
    -- 가시덩굴구릉 모형
    [300] = { top = { "dmb_rfd1_top", 1130, 703, 1.48504, 0.00000, -275.89739, 0.00000, 1.29202, -67.20831, 11.197 },
              big = { "dmb_rfd1_big", 1130, 713, 1.43695, 0.37486, -358.51459, -0.28577, 1.09545, 173.93253, 14.698 } },
    -- 무기고 모형
    [304] = { top = { "dmb_sma1_top", 482, 1010, 1.76826, 0.00000, -1013.75589, 0.00000, 1.53843, -9.88942, 12.060 },
              big = { "dmb_sma1_big", 389, 935, 1.71100, 0.44635, -1151.89956, -0.34027, 1.30437, 267.13745, 15.831 } },
    -- 크롤도크 모형
    [1030391] = { top = { "dmb_kr1_top", 1100, 935, 1.69033, -0.05085, -239.07818, 0.04424, 1.47063, -39.08453, 13.079 },
              big = { "dmb_kr1_big", 975, 954, 1.64843, 0.37747, -449.35943, -0.28776, 1.25667, 212.75131, 17.169 } },
    -- 가라앉은도시 모형
    [1029701] = { top = { "dmb_drc1_top", 1129, 659, 1.42597, -0.09457, -148.54500, -0.09919, 1.41504, -132.03381, 12.313 },
              stack = { "dmb_drc1_stack", 899, 413, 1.09614, 0.41000, -251.48130, -0.30923, 0.79011, 101.08939, 16.921 } },
    [1029702] = { top = { "dmb_drc2_top", 586, 1018, 1.10432, 1.40074, -812.07405, -1.18941, 0.95672, 803.25272, 15.294 },
              stack = { "dmb_drc2_stack", 669, 573, 0.46760, 1.43802, -390.80574, -0.84742, 0.27224, 628.50666, 21.018 } },
    -- 도서관 모형
    [303] = { top = { "dmb_sml1_top", 1119, 710, 1.37387, 0.00000, -146.03331, 0.00000, 1.19530, -54.29665, 11.508 },
              big = { "dmb_sml1_big", 1200, 756, 1.32938, 0.34680, -203.03721, -0.26438, 1.01345, 166.06272, 15.107 } },
    -- 묘지 모형
    [302] = { top = { "dmb_smg1_top", 1109, 481, 1.66261, 0.00000, -309.76131, 0.00000, 1.44651, -361.46055, 11.738 },
              big = { "dmb_smg1_big", 1172, 447, 1.60877, 0.41968, -436.43641, -0.31994, 1.22644, -103.40350, 15.409 } },
    -- 가시덩굴우리 모형
    [301] = { top = { "dmb_rfk1_top", 1133, 513, 1.23898, 0.00000, -20.73678, 0.00000, 1.07794, -123.25969, 9.934 },
              big = { "dmb_rfk1_big", 1076, 510, 1.19886, 0.31275, -134.35172, -0.23842, 0.91395, 53.17037, 13.040 } },
    -- 지하감옥 모형
    [225] = { top = { "dmb_stk1_top", 1121, 695, 1.35316, 0.00000, -115.59371, 0.00000, 1.17728, -44.43150, 10.357 },
              big = { "dmb_stk1_big", 1148, 562, 1.30934, 0.34157, -168.82083, -0.26039, 0.99817, 55.29395, 13.596 } },
    -- 달라란 모형
    [1029591] = { top = { "dmb_dal1_top", 959, 983, 1.54686, 0.70946, -571.13668, -0.61725, 1.34580, 313.27426, 12.543 },
              stack = { "dmb_dal1_stack", 849, 566, 1.01442, 1.02350, -474.34179, -0.61393, 0.60848, 352.02348, 17.238 } },
    [1029592] = { top = { "dmb_dal2_top", 1081, 549, 1.63008, -2.89647, 296.13016, 2.25656, 1.02707, -1365.62193, 17.433 },
              stack = { "dmb_dal2_stack", 949, 341, 2.06526, -1.94359, -270.38725, 0.94148, 1.07924, -705.56159, 23.958 } },
    -- 놈리건 모형
    [226] = { top = { "dmb_gno1_top", 939, 1006, 1.78181, 0.00000, -552.79496, 0.00000, 1.55020, -7.93556, 13.947 },
              stack = { "dmb_gno1_stack", 778, 587, 1.41216, 0.53127, -641.28956, -0.31868, 0.84705, 170.31045, 19.166 } },
    [227] = { top = { "dmb_gno2_top", 1121, 543, 1.37167, 0.00000, -116.39113, 0.00000, 1.19337, -212.77337, 10.736 },
              stack = { "dmb_gno2_stack", 936, 462, 1.08710, 0.40898, -262.28741, -0.24532, 0.65208, 94.92124, 14.754 } },
    [228] = { top = { "dmb_gno3_top", 1122, 744, 1.55581, 0.00000, -263.47919, 0.00000, 1.35359, -103.61774, 10.777 },
              stack = { "dmb_gno3_stack", 991, 409, 1.23305, 0.46389, -284.06460, -0.27826, 0.73962, 48.68082, 14.811 } },
    [229] = { top = { "dmb_gno4_top", 1112, 975, 2.01132, 0.00000, -409.35081, 0.00000, 1.74989, -139.67074, 13.933 },
              stack = { "dmb_gno4_stack", 1119, 451, 1.59406, 0.59971, -426.37068, -0.35972, 0.95617, 56.07677, 19.147 } },
    -- 발굴 모형
    [1029981] = { top = { "dmb_exc1_top", 1125, 504, 1.14589, 0.00142, 26.16576, -0.00123, 0.99695, -49.36012, 9.668 },
              big = { "dmb_exc1_big", 1057, 584, 1.10842, 0.29062, -55.50544, -0.22155, 0.84500, 156.86483, 12.691 } },
    -- 폐광 모형
    [291] = { top = { "dmb_dmn1_top", 956, 990, 1.85355, 0.00000, -323.69797, 0.00000, 1.61263, -67.60114, 14.114 },
              stack = { "dmb_dmn1_stack", 1002, 527, 1.46902, 0.55267, -351.12692, -0.33151, 0.88117, 74.16567, 19.397 } },
    [292] = { top = { "dmb_dmn2_top", 1111, 687, 1.33692, 0.00000, -109.21161, 0.00000, 1.16315, -27.76775, 10.335 },
              stack = { "dmb_dmn2_stack", 810, 449, 1.05957, 0.39862, -252.97653, -0.23911, 0.63556, 153.24563, 14.202 } },
    -- 영주 모형
    [1030651] = { top = { "dmb_hot1_top", 975, 1000, 1.96877, 0.00000, -566.60131, 0.00000, 1.71288, -115.27972, 12.611 },
              big = { "dmb_hot1_big", 903, 878, 1.90502, 0.49696, -754.56502, -0.37886, 1.45228, 109.87399, 16.554 } },
    -- 로데론 모형
    [1029991] = { top = { "dmb_rul1_top", 962, 1003, 2.01710, 0.00000, -588.64225, 0.00000, 1.75492, -103.60810, 12.887 },
              big = { "dmb_rul1_big", 1053, 930, 1.95178, 0.50916, -622.62741, -0.38816, 1.48793, 174.91539, 16.917 } },
    -- 통곡 모형
    [279] = { top = { "dmb_wac1_top", 1134, 663, 1.13006, 0.00000, -8.30529, 0.00000, 0.98318, 0.88059, 9.304 },
              big = { "dmb_wac1_big", 1166, 512, 1.09346, 0.28525, -63.34309, -0.21746, 0.83360, 84.55878, 12.213 } },
    -- 송곳니 모형
    [310] = { top = { "dmb_sfk1_top", 1118, 626, 1.57637, 0.00000, -74.31628, 0.00000, 1.37145, -282.77291, 12.009 },
              stack = { "dmb_sfk1_stack", 837, 449, 1.24934, 0.47001, -275.40956, -0.28193, 0.74938, -3.99708, 16.503 } },
    [311] = { top = { "dmb_sfk2_top", 831, 994, 1.83084, 0.00000, -401.38757, 0.00000, 1.59283, -26.47600, 17.741 },
              stack = { "dmb_sfk2_stack", 428, 691, 1.45102, 0.54588, -596.94972, -0.32744, 0.87035, 204.13918, 24.380 } },
    [312] = { top = { "dmb_sfk3_top", 635, 1001, 1.67401, 0.00000, -649.20589, 0.00000, 1.45643, 4.34209, 19.376 },
              stack = { "dmb_sfk3_stack", 411, 646, 1.32673, 0.49913, -674.97457, -0.29940, 0.79581, 223.26002, 26.627 } },
    [313] = { top = { "dmb_sfk4_top", 799, 983, 2.06272, 0.00000, -623.50360, 0.00000, 1.79461, -206.50073, 23.875 },
              stack = { "dmb_sfk4_stack", 689, 591, 1.63480, 0.61503, -681.84243, -0.36892, 0.98060, 106.67711, 32.810 } },
    [314] = { top = { "dmb_sfk5_top", 907, 978, 2.34491, 0.00000, -709.65728, 0.00000, 2.04012, -235.77143, 27.141 },
              stack = { "dmb_sfk5_stack", 781, 605, 1.85844, 0.69917, -776.15435, -0.41938, 1.11475, 120.57196, 37.298 } },
    [315] = { top = { "dmb_sfk6_top", 875, 982, 1.81787, 0.00000, -674.32949, 0.00000, 1.58162, -78.18042, 18.857 },
              stack = { "dmb_sfk6_stack", 492, 623, 1.44074, 0.54204, -834.75053, -0.32512, 0.86422, 188.18786, 25.914 } },
    [316] = { top = { "dmb_sfk7_top", 1101, 963, 1.79266, 0.00000, -356.63739, 0.00000, 1.55965, -104.15751, 16.930 },
              stack = { "dmb_sfk7_stack", 831, 523, 1.42076, 0.53451, -543.30057, -0.32062, 0.85222, 105.19005, 23.267 } },
    -- 오닉시아의 둥지 모형 (2027-01-02)
    [248] = { top = { "dmb_ony_top", 1063, 990, 1.87013, 0.00000, -486.75895, 0.00000, 1.62705, -111.05292, 14.228 },
              stack = { "dmb_ony_stack", 1055, 661, 1.61217, 0.60652, -516.37024, -0.36381, 0.96703, 208.51228, 21.269 } },
    -- 지하 심굴 모형 (2027-01-02)
    [1030521] = { top = { "dmb_bar1_top", 943, 990, 2.06572, 0.00000, -34.21922, 0.00000, 1.79722, -74.27905, 14.704 },
              stack = { "dmb_bar1_stack", 1072, 604, 1.78078, 0.66995, -127.94019, -0.40186, 1.06817, 75.42302, 21.979 } },
    [1030522] = { top = { "dmb_bar2_top", 823, 990, 2.16436, 0.00000, -122.62470, 0.00000, 1.88304, -133.07500, 15.916 },
              stack = { "dmb_bar2_stack", 710, 715, 1.86582, 0.70195, -372.78911, -0.42105, 1.11918, 85.68347, 23.792 } },
    -- 하이잘 정상 모형 (2027-01-02)
    [1029811] = { top = { "dmb_hy1_top", 1140, 792, 1.46717, 0.00000, 6.57142, 0.00000, 1.27647, -4.05297, 9.748 },
              stack = { "dmb_hy1_stack", 928, 590, 1.26479, 0.47583, -202.10103, -0.28542, 0.75866, 137.57348, 14.572 } },
    [1029812] = { top = { "dmb_hy2_top", 1127, 740, 1.36424, 0.00000, -16.13052, 0.00000, 1.18692, -3.70675, 8.938 },
              stack = { "dmb_hy2_stack", 1184, 374, 1.17606, 0.44245, -43.45678, -0.26540, 0.70544, 80.34715, 13.360 } },
    [1029813] = { top = { "dmb_hy3_top", 1038, 610, 1.68971, 0.00000, -221.40751, 0.00000, 1.47008, -153.01129, 36.971 },
              stack = { "dmb_hy3_stack", 917, 503, 1.45664, 0.54801, -336.63625, -0.32871, 0.87374, 109.32485, 55.265 } },
    [1029814] = { top = { "dmb_hy4_top", 1030, 907, 1.93070, 0.00000, -50.42858, 0.00000, 1.67975, -159.96516, 44.436 },
              stack = { "dmb_hy4_stack", 957, 644, 1.66438, 0.62616, -208.62623, -0.37559, 0.99835, 0.39767, 66.423 } },
    -- 검은심연 모형
    [221] = { top = { "dmb_bfd1_top", 1020, 1004, 1.63721, 0.00000, -110.90909, 0.00000, 1.42441, 52.13619, 11.434 },
              stack = { "dmb_bfd1_stack", 1005, 643, 1.41138, 0.53098, -217.14333, -0.31850, 0.84659, 181.22567, 17.091 } },
    [222] = { top = { "dmb_bfd2_top", 1117, 719, 1.70646, 0.00000, -459.94120, 0.00000, 1.48466, -249.36277, 11.917 },
              stack = { "dmb_bfd2_stack", 1077, 432, 1.47108, 0.55344, -615.47466, -0.33197, 0.88240, 10.38296, 17.814 } },
    [223] = { top = { "dmb_bfd3_top", 1022, 801, 1.93544, 0.00000, -408.92538, 0.00000, 1.68382, -118.12768, 42.048 },
              stack = { "dmb_bfd3_stack", 930, 673, 1.66847, 0.62768, -520.86702, -0.37652, 1.00077, 194.24947, 62.854 } },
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
    -- 지하 심굴 (2027-01-02 · 높이는 어림)
    [1030521] = {
        { 90, 100, 190, 200, 0.07, 0.00 }, { 90, 100, 200, 210, 0.01, 0.07 }, { 90, 100, 210, 220, 0.06, 0.01 }, { 90, 100, 230, 240, 0.03, 0.05 }, { 90, 100, 430, 440, 0.00, -0.07 }, { 100, 110, 180, 190, 0.07, 0.00 },
        { 100, 110, 190, 200, 0.01, -0.06 }, { 100, 110, 230, 240, -0.03, 0.02 }, { 100, 110, 270, 280, -0.01, -0.07 }, { 100, 110, 420, 430, -0.07, 0.00 }, { 100, 110, 430, 440, 0.00, 0.08 }, { 110, 120, 170, 180, 0.08, -0.00 },
        { 110, 120, 400, 410, 0.05, 0.02 }, { 110, 120, 420, 430, 0.00, 0.06 }, { 120, 130, 170, 180, 0.08, 0.16 }, { 120, 130, 270, 280, 0.08, 0.00 }, { 120, 130, 280, 290, 0.00, 0.06 }, { 130, 140, 160, 170, 0.61, 0.02 },
        { 130, 140, 170, 180, 0.00, 0.42 }, { 130, 140, 370, 380, 0.05, 0.01 }, { 140, 150, 160, 170, 0.28, 0.02 }, { 150, 160, 160, 170, 0.01, 0.24 }, { 150, 160, 280, 290, 0.06, 0.00 }, { 160, 170, 160, 170, 0.02, 0.31 },
        { 160, 170, 280, 290, -0.07, 0.00 }, { 170, 180, 280, 290, -0.07, -0.00 }, { 170, 180, 290, 300, -0.00, -0.08 }, { 180, 190, 150, 160, 0.15, -0.00 }, { 190, 200, 300, 310, 0.02, 0.04 }, { 200, 210, 150, 160, 0.01, 0.22 },
        { 210, 220, 150, 160, 0.40, 0.00 }, { 210, 220, 160, 170, 0.02, 0.21 }, { 220, 230, 160, 170, 0.02, 0.19 }, { 220, 230, 420, 430, 0.00, -0.08 }, { 220, 230, 430, 440, -0.07, 0.01 }, { 230, 240, 160, 170, 0.21, 0.01 },
        { 240, 250, 160, 170, -0.06, 0.00 }, { 240, 250, 450, 460, 0.00, -0.05 }, { 250, 260, 110, 120, 0.00, 0.11 }, { 260, 270, 110, 120, 0.11, -0.00 }, { 270, 280, 160, 170, 0.00, 0.07 }, { 280, 290, 160, 170, 0.03, 0.08 },
        { 280, 290, 350, 360, -0.00, 0.07 }, { 290, 300, 160, 170, 0.07, 0.01 }, { 300, 310, 490, 500, 0.00, 0.06 }, { 310, 320, 150, 160, 0.18, 0.01 }, { 310, 320, 160, 170, 0.00, -0.08 }, { 310, 320, 490, 500, -0.00, -0.06 },
        { 320, 330, 150, 160, 0.19, 0.00 }, { 320, 330, 160, 170, 0.00, -0.07 }, { 320, 330, 200, 210, 0.23, 0.21 }, { 320, 330, 210, 220, 0.13, 0.03 }, { 330, 340, 160, 170, 0.19, 0.00 }, { 330, 340, 200, 210, -0.00, -0.05 },
        { 340, 350, 230, 240, 0.00, 0.05 }, { 340, 350, 330, 340, 0.16, 0.16 }, { 350, 360, 230, 240, 0.01, 0.05 }, { 350, 360, 300, 310, 0.06, 0.00 }, { 350, 360, 330, 340, 0.55, 0.55 }, { 360, 370, 330, 340, 0.55, 0.55 },
        { 360, 370, 490, 500, 0.08, -0.00 }, { 370, 380, 230, 240, 0.06, 0.00 }, { 370, 380, 240, 250, 0.01, 0.05 }, { 370, 380, 330, 340, 0.55, 0.55 }, { 370, 380, 490, 500, -0.08, -0.00 }, { 380, 390, 240, 250, 0.05, 0.01 },
        { 380, 390, 290, 300, 0.05, 0.00 }, { 380, 390, 330, 340, 0.55, 0.55 }, { 390, 400, 320, 330, -0.00, 0.55 }, { 390, 400, 330, 340, 0.55, 0.55 }, { 400, 410, 320, 330, 0.00, 0.55 }, { 400, 410, 330, 340, 0.55, 0.55 },
        { 410, 420, 330, 340, 0.55, 0.55 },
        slope = true, up = {},
    },
    [1030522] = {
        { 200, 210, 330, 340, -0.01, -0.45 }, { 200, 210, 340, 350, -0.45, -0.45 }, { 300, 310, 430, 440, -0.06, -0.00 }, { 310, 320, 430, 440, -0.07, -0.00 }, { 320, 330, 430, 440, -0.05, -0.00 }, { 330, 340, 230, 240, 0.07, 0.22 },
        { 330, 340, 240, 250, 0.22, 0.22 }, { 330, 340, 250, 260, 0.22, 0.40 }, { 330, 340, 260, 270, 0.40, 0.40 }, { 330, 340, 270, 280, 0.40, 0.40 }, { 330, 340, 280, 290, 0.40, 0.40 }, { 330, 340, 290, 300, 0.40, 0.40 },
        { 330, 340, 300, 310, 0.40, 0.40 }, { 330, 340, 310, 320, 0.40, 0.23 }, { 330, 340, 320, 330, 0.22, 0.22 }, { 330, 340, 330, 340, 0.22, 0.21 }, { 330, 340, 340, 350, 0.14, -0.00 },
        slope = true, up = {},
    },
    -- 하이잘 정상 (2027-01-02 · 높이는 어림)
    [1029811] = {
        { 100, 110, 550, 560, 0.00, 0.05 }, { 150, 160, 480, 490, -0.00, -0.22 }, { 150, 160, 490, 500, -0.25, -0.25 }, { 160, 170, 490, 500, -0.25, -0.25 }, { 160, 170, 500, 510, -0.25, -0.22 }, { 160, 170, 510, 520, -0.14, -0.00 },
        { 310, 320, 260, 270, 0.06, 0.00 }, { 320, 330, 160, 170, 0.00, 0.08 }, { 320, 330, 260, 270, 0.06, 0.00 }, { 330, 340, 140, 150, 0.08, 0.00 }, { 330, 340, 260, 270, 0.06, 0.00 }, { 340, 350, 260, 270, 0.05, 0.00 },
        { 400, 410, 140, 150, -0.05, -0.60 }, { 400, 410, 150, 160, -0.60, -0.60 }, { 410, 420, 150, 160, -0.60, -0.60 }, { 500, 510, 240, 250, -0.12, -0.00 }, { 510, 520, 240, 250, -0.13, -0.00 }, { 520, 530, 240, 250, -0.28, -0.00 },
        { 530, 540, 240, 250, 0.05, -0.00 }, { 590, 600, 200, 210, 0.15, 0.00 }, { 640, 650, 230, 240, 0.00, 0.07 }, { 670, 680, 260, 270, 0.00, 0.18 },
        slope = true, up = {},
    },
    [1029812] = {
        { 160, 170, 110, 120, -0.55, -0.55 }, { 160, 170, 120, 130, -0.55, -0.55 }, { 170, 180, 120, 130, -0.55, -0.55 }, { 170, 180, 130, 140, -0.55, -0.55 }, { 180, 190, 140, 150, -0.55, -0.55 }, { 180, 190, 150, 160, -0.55, -0.55 },
        { 190, 200, 150, 160, -0.55, -0.55 }, { 190, 200, 160, 170, -0.55, -0.39 }, { 200, 210, 160, 170, -0.55, -0.53 }, { 210, 220, 160, 170, -0.36, -0.55 }, { 210, 220, 170, 180, -0.55, -0.55 }, { 220, 230, 170, 180, -0.55, -0.55 },
        { 280, 290, 210, 220, -0.00, -0.08 }, { 280, 290, 220, 230, -0.12, -0.53 }, { 290, 300, 230, 240, -0.55, -0.55 }, { 300, 310, 230, 240, -0.55, -0.55 }, { 300, 310, 240, 250, -0.55, -0.55 }, { 310, 320, 240, 250, -0.55, -0.55 },
        { 310, 320, 250, 260, -0.55, -0.55 }, { 320, 330, 250, 260, -0.55, -0.55 }, { 320, 330, 260, 270, -0.55, -0.55 }, { 330, 340, 260, 270, -0.54, -0.16 },
        slope = true, up = {},
    },
    -- 검은심연 (2026-12-31 · 높이는 어림): 모형 높이를 길이 지나는 칸마다 옮겨 적음
    [221] = {
        { 190, 200, 290, 300, -0.29, -0.02 }, { 200, 210, 300, 310, -0.30, -0.03 }, { 210, 220, 300, 310, -0.30, -0.30 }, { 220, 230, 300, 310, -0.30, -0.30 }, { 230, 240, 300, 310, -0.30, -0.30 }, { 230, 240, 310, 320, -0.30, -0.30 },
        { 240, 250, 310, 320, -0.30, -0.30 }, { 240, 250, 320, 330, -0.30, -0.30 }, { 240, 250, 330, 340, -0.30, -0.30 }, { 250, 260, 320, 330, -0.30, -0.30 }, { 250, 260, 330, 340, -0.30, -0.30 }, { 250, 260, 340, 350, -0.30, -0.30 },
        { 250, 260, 350, 360, -0.30, -0.30 }, { 250, 260, 360, 370, -0.30, -0.30 }, { 250, 260, 370, 380, -0.30, -0.30 }, { 260, 270, 330, 340, -0.30, -0.30 }, { 260, 270, 380, 390, -0.30, -0.30 }, { 260, 270, 390, 400, -0.30, -0.30 },
        { 260, 270, 400, 410, -0.30, -0.30 }, { 260, 270, 410, 420, -0.30, -0.04 }, { 270, 280, 340, 350, -0.30, -0.30 }, { 270, 280, 410, 420, -0.30, -0.29 }, { 270, 280, 420, 430, -0.26, -0.26 }, { 270, 280, 430, 440, -0.29, -0.30 },
        { 270, 280, 440, 450, -0.30, -0.30 }, { 280, 290, 340, 350, -0.30, -0.30 }, { 280, 290, 440, 450, -0.30, -0.30 }, { 280, 290, 450, 460, -0.30, -0.30 }, { 280, 290, 460, 470, -0.30, -0.30 }, { 280, 290, 470, 480, -0.30, -0.30 },
        { 290, 300, 350, 360, -0.30, -0.30 }, { 290, 300, 470, 480, -0.30, -0.30 }, { 290, 300, 480, 490, -0.30, -0.30 }, { 290, 300, 490, 500, -0.30, -0.30 }, { 300, 310, 350, 360, -0.30, -0.25 }, { 300, 310, 360, 370, -0.09, -0.00 },
        { 300, 310, 490, 500, -0.30, -0.30 }, { 300, 310, 500, 510, -0.30, -0.30 }, { 300, 310, 510, 520, -0.30, -0.30 }, { 300, 310, 520, 530, -0.30, -0.30 }, { 310, 320, 460, 470, -0.29, -0.30 }, { 310, 320, 470, 480, -0.30, -0.30 },
        { 310, 320, 480, 490, -0.30, -0.30 }, { 310, 320, 490, 500, -0.30, -0.30 }, { 310, 320, 500, 510, -0.30, -0.30 }, { 310, 320, 510, 520, -0.30, -0.30 }, { 310, 320, 520, 530, -0.30, -0.30 }, { 310, 320, 530, 540, -0.30, -0.11 },
        { 310, 320, 540, 550, -0.19, -0.26 }, { 310, 320, 550, 560, -0.15, -0.00 }, { 320, 330, 450, 460, 0.00, -0.14 }, { 340, 350, 250, 260, -0.30, -0.30 }, { 360, 370, 360, 370, -0.30, -0.30 }, { 360, 370, 370, 380, -0.27, -0.00 },
        { 370, 380, 350, 360, -0.30, -0.30 }, { 380, 390, 340, 350, -0.30, -0.30 }, { 380, 390, 350, 360, -0.30, -0.30 }, { 390, 400, 340, 350, -0.08, -0.30 }, { 390, 400, 610, 620, -0.10, -0.17 }, { 400, 410, 610, 620, -0.02, -0.30 },
        { 410, 420, 610, 620, -0.00, -0.13 }, { 420, 430, 610, 620, 0.00, -0.09 }, { 420, 430, 620, 630, -0.26, -0.30 }, { 430, 440, 620, 630, -0.16, -0.30 }, { 450, 460, 70, 80, 0.95, 0.95 }, { 460, 470, 70, 80, 0.95, 0.95 },
        { 460, 470, 80, 90, 0.95, 0.92 }, { 470, 480, 80, 90, 0.94, 0.63 }, { 470, 480, 290, 300, -0.27, -0.17 }, { 480, 490, 80, 90, 0.84, 0.77 }, { 480, 490, 90, 100, 0.81, 0.87 }, { 480, 490, 270, 280, -0.13, -0.22 },
        { 480, 490, 280, 290, -0.23, -0.26 }, { 480, 490, 290, 300, -0.27, -0.30 }, { 490, 500, 90, 100, 0.91, 0.88 }, { 490, 500, 100, 110, 0.87, 0.83 }, { 490, 500, 250, 260, 0.03, 0.17 }, { 490, 500, 260, 270, 0.16, -0.15 },
        { 500, 510, 100, 110, 0.87, 0.83 }, { 500, 510, 110, 120, 0.82, 0.79 }, { 500, 510, 230, 240, -0.01, -0.04 }, { 500, 510, 240, 250, -0.05, 0.20 }, { 500, 510, 590, 600, -0.00, -0.26 }, { 510, 520, 120, 130, 0.78, 0.74 },
        { 510, 520, 130, 140, 0.74, 0.70 }, { 510, 520, 200, 210, 0.42, 0.13 }, { 510, 520, 210, 220, 0.09, 0.05 }, { 510, 520, 220, 230, 0.04, 0.00 }, { 520, 530, 130, 140, 0.74, 0.70 }, { 520, 530, 140, 150, 0.69, 0.65 },
        { 520, 530, 150, 160, 0.65, 0.61 }, { 520, 530, 160, 170, 0.60, 0.57 }, { 520, 530, 170, 180, 0.56, 0.52 }, { 520, 530, 180, 190, 0.51, 0.48 }, { 520, 530, 190, 200, 0.47, 0.44 }, { 520, 530, 200, 210, 0.43, 0.38 },
        { 530, 540, 350, 360, -0.05, -0.30 }, { 540, 550, 380, 390, -0.30, -0.30 }, { 540, 550, 390, 400, -0.30, -0.30 }, { 540, 550, 400, 410, -0.30, -0.27 }, { 550, 560, 400, 410, -0.30, -0.30 }, { 550, 560, 410, 420, -0.30, -0.30 },
        { 550, 560, 420, 430, -0.30, -0.30 }, { 550, 560, 550, 560, -0.00, -0.27 }, { 560, 570, 420, 430, -0.10, -0.30 }, { 560, 570, 430, 440, -0.30, -0.30 }, { 560, 570, 440, 450, -0.26, -0.00 },
        slope = true, up = {  },
    },
    [222] = {
        { 320, 330, 430, 440, 0.30, 0.30 }, { 330, 340, 430, 440, 0.30, 0.30 }, { 340, 350, 430, 440, -0.01, 0.30 }, { 350, 360, 430, 440, 0.04, 0.30 }, { 360, 370, 430, 440, 0.08, 0.30 }, { 370, 380, 430, 440, 0.30, 0.30 },
        { 380, 390, 430, 440, 0.26, 0.30 }, { 390, 400, 430, 440, 0.15, 0.30 }, { 400, 410, 430, 440, 0.16, 0.30 }, { 400, 410, 440, 450, 0.30, 0.30 }, { 400, 410, 450, 460, 0.30, 0.30 }, { 400, 410, 460, 470, 0.30, 0.30 },
        { 400, 410, 480, 490, 0.30, 0.30 }, { 400, 410, 490, 500, 0.30, 0.30 }, { 400, 410, 500, 510, 0.29, 0.00 }, { 410, 420, 460, 470, 0.22, 0.28 }, { 410, 420, 470, 480, 0.29, 0.30 }, { 410, 420, 480, 490, 0.30, 0.30 },
        { 410, 420, 500, 510, 0.29, 0.00 }, { 420, 430, 500, 510, -0.25, -0.30 }, { 420, 430, 530, 540, -0.30, -0.03 }, { 430, 440, 530, 540, -0.30, -0.03 }, { 460, 470, 470, 480, -0.30, -0.30 }, { 460, 470, 540, 550, 0.26, 0.26 },
        { 470, 480, 540, 550, 0.21, 0.17 }, { 480, 490, 530, 540, 0.35, 0.35 }, { 480, 490, 540, 550, 0.35, 0.35 }, { 490, 500, 530, 540, 0.35, 0.35 }, { 500, 510, 520, 530, 0.35, 0.35 }, { 500, 510, 530, 540, 0.35, 0.35 },
        { 510, 520, 520, 530, 0.35, 0.35 }, { 520, 530, 520, 530, 0.35, 0.35 }, { 520, 530, 560, 570, 0.35, 0.35 }, { 530, 540, 520, 530, 0.35, 0.35 }, { 530, 540, 530, 540, 0.35, 0.35 }, { 540, 550, 530, 540, 0.35, 0.35 },
        { 540, 550, 540, 550, 0.35, 0.35 }, { 710, 720, 570, 580, -0.20, -0.00 }, { 730, 740, 570, 580, -0.00, -0.29 }, { 740, 750, 570, 580, -0.25, -0.30 }, { 750, 760, 570, 580, -0.30, -0.30 }, { 760, 770, 570, 580, -0.30, -0.30 },
        { 770, 780, 570, 580, -0.30, -0.30 }, { 780, 790, 570, 580, -0.30, -0.30 }, { 790, 800, 570, 580, -0.30, -0.30 }, { 800, 810, 560, 570, -0.30, -0.30 }, { 800, 810, 570, 580, -0.30, -0.30 }, { 810, 820, 560, 570, -0.07, -0.30 },
        { 820, 830, 560, 570, -0.00, -0.30 }, { 830, 840, 560, 570, -0.01, -0.30 }, { 830, 840, 570, 580, -0.30, -0.30 }, { 840, 850, 570, 580, -0.30, -0.30 }, { 850, 860, 570, 580, -0.30, -0.30 }, { 860, 870, 570, 580, -0.30, -0.30 },
        { 870, 880, 610, 620, -0.30, -0.18 },
        slope = true, up = { { 316.1, 440.1, 334.2, 440.1 }, { 445.3, 540.9, 463.4, 543.2 } },
    },
    [223] = {
        { 270, 280, 340, 350, -0.30, -0.30 }, { 270, 280, 430, 440, -0.29, -0.13 }, { 280, 290, 340, 350, -0.30, -0.30 }, { 280, 290, 430, 440, -0.29, -0.13 }, { 290, 300, 350, 360, -0.30, -0.30 }, { 290, 300, 430, 440, -0.29, -0.13 },
        { 310, 320, 360, 370, -0.30, -0.30 }, { 310, 320, 430, 440, -0.30, -0.17 }, { 320, 330, 360, 370, -0.30, -0.30 }, { 320, 330, 420, 430, -0.30, -0.30 }, { 340, 350, 370, 380, -0.30, -0.30 }, { 340, 350, 420, 430, -0.30, -0.30 },
        { 350, 360, 370, 380, -0.30, -0.30 }, { 350, 360, 420, 430, -0.30, -0.29 }, { 360, 370, 380, 390, -0.30, -0.30 }, { 360, 370, 420, 430, -0.28, -0.19 }, { 380, 390, 390, 400, -0.30, -0.30 }, { 380, 390, 420, 430, -0.22, -0.13 },
        { 390, 400, 390, 400, -0.30, -0.30 }, { 390, 400, 420, 430, -0.12, -0.19 }, { 400, 410, 400, 410, -0.30, -0.29 }, { 410, 420, 420, 430, -0.30, -0.30 }, { 420, 430, 410, 420, -0.30, -0.30 }, { 430, 440, 410, 420, -0.30, -0.30 },
        { 440, 450, 410, 420, -0.30, -0.30 }, { 450, 460, 410, 420, -0.30, -0.30 }, { 460, 470, 400, 410, -0.30, -0.30 }, { 460, 470, 410, 420, -0.30, -0.30 }, { 470, 480, 400, 410, -0.30, -0.30 }, { 480, 490, 390, 400, -0.30, -0.30 },
        { 480, 490, 400, 410, -0.30, -0.30 }, { 490, 500, 390, 400, -0.30, -0.30 }, { 500, 510, 380, 390, -0.30, -0.30 }, { 510, 520, 360, 370, -0.01, -0.13 }, { 510, 520, 370, 380, -0.17, -0.30 }, { 520, 530, 350, 360, -0.12, -0.02 },
        { 520, 530, 360, 370, -0.02, -0.13 }, { 530, 540, 330, 340, -0.30, -0.30 }, { 530, 540, 340, 350, -0.30, -0.29 }, { 540, 550, 300, 310, -0.30, -0.30 }, { 540, 550, 310, 320, -0.30, -0.30 }, { 540, 550, 320, 330, -0.30, -0.30 },
        { 540, 550, 330, 340, -0.30, -0.30 }, { 550, 560, 280, 290, -0.30, -0.30 }, { 550, 560, 290, 300, -0.30, -0.30 }, { 550, 560, 300, 310, -0.30, -0.30 }, { 560, 570, 260, 270, -0.30, -0.30 }, { 560, 570, 270, 280, -0.30, -0.30 },
        { 570, 580, 230, 240, -0.30, -0.30 }, { 570, 580, 240, 250, -0.30, -0.30 }, { 570, 580, 250, 260, -0.30, -0.30 }, { 580, 590, 200, 210, -0.30, -0.30 }, { 580, 590, 210, 220, -0.30, -0.30 }, { 580, 590, 220, 230, -0.30, -0.30 },
        slope = true, up = {  },
    },
    -- 송곳니성채 (2026-12-31 · 높이는 어림): 모형 높이를 길이 지나는 칸마다 옮겨 적음
    [310] = {
        { 140, 150, 580, 590, 0.80, 0.80 }, { 150, 160, 580, 590, 0.80, 0.80 }, { 150, 160, 590, 600, 0.80, 0.80 }, { 160, 170, 590, 600, 0.80, 0.80 }, { 160, 170, 600, 610, 0.80, 0.80 }, { 170, 180, 600, 610, 0.80, 0.80 },
        { 180, 190, 600, 610, 0.80, 0.80 }, { 190, 200, 600, 610, 0.80, 0.80 }, { 200, 210, 590, 600, 0.80, 0.80 }, { 200, 210, 600, 610, 0.80, 0.80 }, { 210, 220, 570, 580, 0.80, 0.80 }, { 210, 220, 580, 590, 0.80, 0.80 },
        { 220, 230, 550, 560, 0.80, 0.80 }, { 220, 230, 560, 570, 0.80, 0.80 }, { 220, 230, 570, 580, 0.80, 0.80 }, { 230, 240, 530, 540, 0.80, 0.80 }, { 230, 240, 540, 550, 0.80, 0.80 }, { 230, 240, 550, 560, 0.80, 0.80 },
        { 240, 250, 510, 520, 0.80, 0.80 }, { 240, 250, 520, 530, 0.80, 0.80 }, { 250, 260, 490, 500, 0.80, 0.80 }, { 250, 260, 500, 510, 0.80, 0.80 }, { 260, 270, 480, 490, 0.80, 0.80 }, { 260, 270, 490, 500, 0.80, 0.80 },
        { 270, 280, 400, 410, 0.80, 0.80 }, { 270, 280, 470, 480, 0.80, 0.80 }, { 270, 280, 480, 490, 0.80, 0.80 }, { 280, 290, 400, 410, 0.80, 0.80 }, { 280, 290, 410, 420, 0.80, 0.80 }, { 280, 290, 420, 430, 0.80, 0.80 },
        { 280, 290, 430, 440, 0.80, 0.80 }, { 280, 290, 440, 450, 0.80, 0.80 }, { 280, 290, 450, 460, 0.80, 0.80 }, { 280, 290, 460, 470, 0.80, 0.80 }, { 280, 290, 470, 480, 0.80, 0.80 }, { 290, 300, 420, 430, 0.80, 0.80 },
        { 290, 300, 430, 440, 0.80, 0.80 }, { 290, 300, 440, 450, 0.80, 0.80 }, { 300, 310, 440, 450, 0.80, 0.80 }, { 300, 310, 450, 460, 0.80, 0.80 }, { 310, 320, 450, 460, 0.80, 0.80 }, { 310, 320, 460, 470, 0.80, 0.80 },
        { 320, 330, 400, 410, -0.35, -0.35 }, { 320, 330, 460, 470, 0.80, 0.80 }, { 330, 340, 460, 470, 0.89, 0.89 }, { 340, 350, 450, 460, 0.98, 0.98 }, { 340, 350, 460, 470, 0.98, 0.98 }, { 350, 360, 440, 450, 1.06, 1.06 },
        { 350, 360, 450, 460, 1.06, 1.06 }, { 360, 370, 430, 440, 1.15, 1.15 }, { 360, 370, 440, 450, 1.15, 1.15 }, { 390, 400, 260, 270, -0.35, -0.35 }, { 390, 400, 270, 280, -0.35, -0.35 }, { 390, 400, 280, 290, -0.35, -0.35 },
        { 390, 400, 290, 300, -0.35, -0.35 }, { 390, 400, 300, 310, -0.35, -0.35 }, { 390, 400, 310, 320, -0.35, -0.35 }, { 390, 400, 320, 330, -0.35, -0.35 }, { 390, 400, 330, 340, -0.35, -0.35 }, { 390, 400, 340, 350, -0.35, -0.35 },
        { 390, 400, 350, 360, -0.35, -0.35 }, { 400, 410, 350, 360, -0.35, -0.35 }, { 400, 410, 360, 370, -0.35, -0.35 }, { 400, 410, 370, 380, -0.35, -0.35 }, { 410, 420, 370, 380, -0.35, -0.35 }, { 410, 420, 380, 390, -0.35, -0.35 },
        { 420, 430, 380, 390, -0.35, -0.35 }, { 430, 440, 380, 390, -0.35, -0.35 }, { 430, 440, 390, 400, -0.35, -0.35 }, { 440, 450, 390, 400, -0.35, -0.35 }, { 450, 460, 390, 400, -0.35, -0.35 }, { 460, 470, 400, 410, -0.35, -0.35 },
        { 470, 480, 400, 410, -0.35, -0.35 }, { 480, 490, 400, 410, -0.35, -0.35 }, { 490, 500, 400, 410, -0.35, -0.35 }, { 490, 500, 410, 420, -0.35, -0.35 }, { 500, 510, 410, 420, -0.35, -0.35 }, { 510, 520, 410, 420, -0.35, -0.35 },
        { 510, 520, 420, 430, -0.35, -0.35 }, { 520, 530, 420, 430, -0.35, -0.35 }, { 530, 540, 430, 440, -0.35, -0.35 }, { 540, 550, 430, 440, -0.35, -0.35 }, { 550, 560, 380, 390, -0.35, -0.35 }, { 550, 560, 430, 440, -0.35, -0.35 },
        { 550, 560, 440, 450, -0.35, -0.35 }, { 560, 570, 440, 450, -0.35, -0.35 }, { 570, 580, 440, 450, -0.35, -0.35 }, { 580, 590, 440, 450, -0.35, -0.35 }, { 590, 600, 440, 450, -0.35, -0.35 }, { 590, 600, 450, 460, -0.35, -0.35 },
        { 600, 610, 350, 360, -0.03, -0.06 }, { 600, 610, 360, 370, -0.07, -0.11 }, { 600, 610, 370, 380, -0.12, -0.15 }, { 600, 610, 380, 390, -0.16, -0.20 }, { 600, 610, 390, 400, -0.20, -0.24 }, { 600, 610, 400, 410, -0.25, -0.28 },
        { 600, 610, 410, 420, -0.29, -0.33 }, { 600, 610, 420, 430, -0.34, -0.35 }, { 600, 610, 450, 460, -0.35, -0.35 }, { 600, 610, 460, 470, -0.35, -0.35 }, { 610, 620, 430, 440, -0.35, -0.35 }, { 610, 620, 440, 450, -0.35, -0.35 },
        { 610, 620, 450, 460, -0.35, -0.35 }, { 610, 620, 460, 470, -0.35, -0.35 }, { 610, 620, 470, 480, -0.35, -0.35 }, { 620, 630, 460, 470, -0.35, -0.35 }, { 620, 630, 470, 480, -0.35, -0.35 }, { 630, 640, 460, 470, -0.35, -0.35 },
        { 630, 640, 470, 480, -0.35, -0.35 }, { 640, 650, 470, 480, -0.35, -0.35 }, { 650, 660, 470, 480, -0.35, -0.35 }, { 650, 660, 480, 490, -0.35, -0.35 }, { 660, 670, 480, 490, -0.35, -0.35 }, { 710, 720, 350, 360, -0.03, -0.06 },
        { 710, 720, 360, 370, -0.07, -0.11 }, { 710, 720, 370, 380, -0.12, -0.15 }, { 710, 720, 380, 390, -0.16, -0.20 },
        slope = true, up = { { 609.0, 429.5, 609.0, 369.8 } },
    },
    [311] = {
        { 280, 290, 590, 600, 0.23, 0.23 }, { 290, 300, 580, 590, 0.18, 0.18 }, { 290, 300, 590, 600, 0.18, 0.18 }, { 300, 310, 570, 580, 0.14, 0.14 }, { 300, 310, 580, 590, 0.14, 0.14 }, { 310, 320, 560, 570, 0.10, 0.10 },
        { 310, 320, 570, 580, 0.10, 0.10 }, { 320, 330, 550, 560, 0.06, 0.06 }, { 320, 330, 560, 570, 0.06, 0.06 },
        slope = true, up = {  },
    },
    [312] = {
        { 440, 450, 550, 560, 1.05, 1.05 }, { 440, 450, 560, 570, 1.05, 1.05 }, { 440, 450, 570, 580, 1.05, 1.05 }, { 440, 450, 580, 590, 1.05, 1.05 }, { 440, 450, 590, 600, 1.05, 1.05 }, { 450, 460, 380, 390, 0.31, 0.30 },
        { 450, 460, 390, 400, 0.30, 0.30 }, { 450, 460, 400, 410, 0.30, 0.30 }, { 450, 460, 540, 550, 1.05, 1.05 }, { 450, 460, 550, 560, 1.05, 1.05 }, { 450, 460, 590, 600, 1.05, 1.05 }, { 450, 460, 600, 610, 1.05, 1.05 },
        { 460, 470, 350, 360, 0.37, 0.36 }, { 460, 470, 360, 370, 0.35, 0.34 }, { 460, 470, 370, 380, 0.33, 0.30 }, { 460, 470, 380, 390, 0.30, 0.30 }, { 460, 470, 400, 410, 0.28, 0.27 }, { 460, 470, 410, 420, 0.27, 0.25 },
        { 460, 470, 530, 540, 1.05, 1.05 }, { 460, 470, 600, 610, 1.05, 1.05 }, { 470, 480, 340, 350, 0.40, 0.39 }, { 470, 480, 350, 360, 0.38, 0.37 }, { 470, 480, 410, 420, 0.21, 0.19 }, { 470, 480, 420, 430, 0.19, 0.01 },
        { 470, 480, 530, 540, 1.05, 1.05 }, { 470, 480, 600, 610, 1.05, 1.05 }, { 480, 490, 300, 310, 0.49, 0.47 }, { 480, 490, 320, 330, 0.45, 0.43 }, { 480, 490, 420, 430, 0.13, 0.11 }, { 480, 490, 530, 540, 1.05, 1.05 },
        { 480, 490, 600, 610, 1.05, 1.05 }, { 490, 500, 280, 290, 0.53, 0.52 }, { 490, 500, 420, 430, 0.08, 0.07 }, { 490, 500, 530, 540, 1.05, 1.05 }, { 490, 500, 600, 610, 1.05, 1.05 }, { 500, 510, 270, 280, 0.56, 0.54 },
        { 500, 510, 420, 430, 0.03, 0.01 }, { 500, 510, 530, 540, 1.05, 1.05 }, { 500, 510, 590, 600, 1.05, 1.05 }, { 500, 510, 600, 610, 1.05, 1.05 }, { 510, 520, 230, 240, 0.64, 0.63 }, { 510, 520, 250, 260, 0.60, 0.59 },
        { 510, 520, 530, 540, 1.05, 1.05 }, { 510, 520, 590, 600, 1.05, 1.05 }, { 510, 520, 600, 610, 1.05, 1.05 }, { 520, 530, 210, 220, 0.69, 0.67 }, { 520, 530, 530, 540, 1.05, 1.05 }, { 530, 540, 190, 200, 0.74, 0.72 },
        { 530, 540, 520, 530, 1.05, 1.05 }, { 540, 550, 170, 180, 0.78, 0.77 }, { 540, 550, 490, 500, 0.90, 0.90 }, { 540, 550, 510, 520, 0.90, 0.90 }, { 550, 560, 130, 140, 0.87, 0.85 }, { 550, 560, 150, 160, 0.83, 0.81 },
        { 550, 560, 470, 480, 0.90, 0.90 }, { 550, 560, 480, 490, 0.90, 0.90 }, { 560, 570, 110, 120, 0.90, 0.90 }, { 560, 570, 120, 130, 0.89, 0.88 }, { 560, 570, 130, 140, 0.87, 0.86 }, { 560, 570, 450, 460, 0.90, 0.90 },
        { 570, 580, 100, 110, 0.90, 0.90 }, { 570, 580, 110, 120, 0.90, 0.90 }, { 570, 580, 430, 440, 0.90, 0.90 }, { 570, 580, 440, 450, 0.90, 0.90 }, { 580, 590, 100, 110, 0.90, 0.90 }, { 580, 590, 400, 410, 0.90, 0.90 },
        { 580, 590, 410, 420, 0.90, 0.90 }, { 590, 600, 100, 110, 0.90, 0.90 }, { 590, 600, 370, 380, 0.90, 0.90 }, { 590, 600, 380, 390, 0.90, 0.90 }, { 600, 610, 100, 110, 0.90, 0.90 }, { 600, 610, 110, 120, 0.90, 0.90 },
        { 600, 610, 350, 360, 0.90, 0.90 }, { 610, 620, 110, 120, 0.90, 0.90 }, { 610, 620, 320, 330, 0.90, 0.90 }, { 610, 620, 340, 350, 0.90, 0.90 }, { 620, 630, 110, 120, 0.90, 0.90 }, { 620, 630, 120, 130, 0.90, 0.90 },
        { 620, 630, 290, 300, 0.90, 0.90 }, { 620, 630, 300, 310, 0.90, 0.90 }, { 630, 640, 120, 130, 0.90, 0.90 }, { 630, 640, 270, 280, 0.90, 0.90 }, { 640, 650, 120, 130, 0.90, 0.90 }, { 640, 650, 130, 140, 0.90, 0.90 },
        { 640, 650, 240, 250, 0.90, 0.90 }, { 640, 650, 250, 260, 0.90, 0.90 }, { 650, 660, 130, 140, 0.90, 0.90 }, { 650, 660, 220, 230, 0.90, 0.90 }, { 660, 670, 130, 140, 0.90, 0.90 }, { 660, 670, 140, 150, 0.90, 0.90 },
        { 660, 670, 180, 190, 0.90, 0.90 }, { 660, 670, 190, 200, 0.90, 0.90 }, { 660, 670, 200, 210, 0.90, 0.90 }, { 670, 680, 140, 150, 0.90, 0.90 }, { 670, 680, 150, 160, 0.90, 0.90 }, { 670, 680, 160, 170, 0.90, 0.90 },
        { 670, 680, 170, 180, 0.90, 0.90 }, { 670, 680, 180, 190, 0.90, 0.90 },
        slope = true, up = { { 461.5, 370.7, 514.0, 232.7 } },
    },
    [313] = {
        { 350, 360, 310, 320, 0.54, 0.55 }, { 350, 360, 320, 330, 0.55, 0.57 }, { 350, 360, 330, 340, 0.57, 0.59 }, { 350, 360, 340, 350, 0.59, 0.60 }, { 350, 360, 350, 360, 0.60, 0.62 }, { 350, 360, 360, 370, 0.62, 0.63 },
        { 350, 360, 370, 380, 0.63, 0.65 }, { 360, 370, 280, 290, 0.15, 0.04 }, { 360, 370, 290, 300, 0.04, 0.04 }, { 360, 370, 300, 310, 0.04, 0.04 }, { 360, 370, 310, 320, 0.04, 0.04 }, { 360, 370, 370, 380, 0.64, 0.65 },
        { 360, 370, 380, 390, 0.65, 0.67 }, { 360, 370, 390, 400, 0.67, 0.68 }, { 360, 370, 400, 410, 0.68, 0.69 }, { 360, 370, 410, 420, 0.70, 0.71 }, { 370, 380, 410, 420, 0.70, 0.72 }, { 370, 380, 420, 430, 0.72, 0.73 },
        { 370, 380, 430, 440, 0.73, 0.74 }, { 380, 390, 430, 440, 0.74, 0.75 }, { 380, 390, 440, 450, 0.75, 0.76 }, { 380, 390, 450, 460, 0.76, 0.77 }, { 380, 390, 460, 470, 0.77, 0.78 },
        slope = true, up = { { 349.7, 219.6, 349.7, 370.8 } },
    },
    [314] = {
        { 350, 360, 290, 300, 0.51, 0.52 }, { 350, 360, 300, 310, 0.52, 0.54 }, { 350, 360, 310, 320, 0.54, 0.55 }, { 350, 360, 320, 330, 0.55, 0.57 }, { 350, 360, 330, 340, 0.57, 0.59 }, { 350, 360, 340, 350, 0.59, 0.60 },
        { 350, 360, 350, 360, 0.60, 0.62 }, { 350, 360, 360, 370, 0.62, 0.63 }, { 350, 360, 370, 380, 0.63, 0.65 }, { 350, 360, 380, 390, 0.65, 0.66 }, { 350, 360, 390, 400, 0.66, 0.67 }, { 360, 370, 260, 270, 0.45, 0.42 },
        { 360, 370, 270, 280, 0.36, 0.15 }, { 360, 370, 280, 290, 0.15, 0.04 }, { 360, 370, 290, 300, 0.04, 0.04 }, { 360, 370, 390, 400, 0.67, 0.68 }, { 360, 370, 400, 410, 0.68, 0.69 }, { 360, 370, 410, 420, 0.70, 0.71 },
        { 360, 370, 420, 430, 0.71, 0.72 }, { 370, 380, 240, 250, 0.14, 0.00 }, { 370, 380, 420, 430, 0.72, 0.73 }, { 370, 380, 430, 440, 0.73, 0.74 }, { 370, 380, 440, 450, 0.74, 0.75 }, { 380, 390, 440, 450, 0.75, 0.76 },
        { 380, 390, 450, 460, 0.76, 0.77 }, { 380, 390, 460, 470, 0.77, 0.78 }, { 450, 460, 310, 320, -0.90, -0.90 }, { 450, 460, 320, 330, -0.90, -0.89 }, { 450, 460, 330, 340, -0.87, -0.14 }, { 460, 470, 290, 300, -0.90, -0.90 },
        { 460, 470, 300, 310, -0.90, -0.90 }, { 470, 480, 290, 300, -0.90, -0.90 }, { 480, 490, 280, 290, -0.90, -0.90 }, { 480, 490, 290, 300, -0.90, -0.90 }, { 490, 500, 270, 280, -0.90, -0.90 }, { 490, 500, 280, 290, -0.90, -0.90 },
        { 500, 510, 270, 280, -0.90, -0.90 }, { 510, 520, 270, 280, -0.90, -0.90 }, { 520, 530, 260, 270, -0.90, -0.90 }, { 520, 530, 270, 280, -0.90, -0.90 }, { 530, 540, 260, 270, -0.90, -0.90 }, { 540, 550, 260, 270, -0.90, -0.90 },
        { 550, 560, 260, 270, -0.90, -0.90 }, { 560, 570, 260, 270, -0.90, -0.90 }, { 570, 580, 260, 270, -0.90, -0.90 }, { 580, 590, 250, 260, -0.90, -0.90 }, { 580, 590, 260, 270, -0.90, -0.90 }, { 590, 600, 220, 230, -0.24, -0.90 },
        { 590, 600, 230, 240, -0.90, -0.90 }, { 590, 600, 240, 250, -0.90, -0.90 },
        slope = true, up = { { 349.7, 219.6, 349.7, 370.8 } },
    },
    [315] = {
        { 640, 650, 140, 150, 0.35, 0.35 }, { 650, 660, 140, 150, 0.35, 0.35 }, { 650, 660, 150, 160, 0.35, 0.35 }, { 660, 670, 150, 160, 0.35, 0.35 }, { 660, 670, 160, 170, 0.35, 0.35 }, { 670, 680, 160, 170, 0.34, 0.35 },
        { 670, 680, 170, 180, 0.35, 0.35 }, { 680, 690, 180, 190, 0.32, 0.33 }, { 680, 690, 190, 200, 0.33, 0.34 }, { 690, 700, 190, 200, 0.24, 0.26 }, { 690, 700, 200, 210, 0.26, 0.25 }, { 690, 700, 210, 220, 0.23, 0.15 },
        { 700, 710, 210, 220, 0.10, 0.05 }, { 700, 710, 220, 230, 0.04, 0.01 },
        slope = true, up = { { 728.2, 271.4, 687.8, 200.7 } },
    },
    [316] = {
        { 410, 420, 210, 220, 0.30, 0.23 }, { 420, 430, 210, 220, 0.30, 0.30 }, { 430, 440, 200, 210, 0.30, 0.30 }, { 430, 440, 210, 220, 0.30, 0.30 }, { 440, 450, 190, 200, 0.30, 0.30 }, { 440, 450, 200, 210, 0.30, 0.30 },
        { 450, 460, 160, 170, 0.30, 0.30 }, { 450, 460, 170, 180, 0.30, 0.30 }, { 450, 460, 180, 190, 0.30, 0.30 }, { 450, 460, 190, 200, 0.30, 0.30 }, { 460, 470, 140, 150, 0.30, 0.30 }, { 460, 470, 150, 160, 0.30, 0.30 },
        { 460, 470, 160, 170, 0.30, 0.25 }, { 470, 480, 140, 150, 0.00, 0.30 },
        slope = true, up = {  },
    },
    -- 통곡의동굴 (2026-12-31 · 높이는 어림): 강은 낮고 베르단 쪽이 높아요
    [279] = {
        { 48, 56, 200, 208, 0.70, 0.70, x = 1 }, { 48, 56, 208, 216, 0.70, 0.70, x = 1 }, { 48, 56, 216, 224, 0.70, 0.70, x = 1 }, { 56, 64, 192, 200, 0.70, 0.70, x = 1 }, { 56, 64, 200, 208, 0.70, 0.70, x = 1 },
        { 56, 64, 224, 232, 0.70, 0.70, x = 1 }, { 56, 64, 232, 240, 0.70, 0.69, x = 1 }, { 56, 64, 240, 248, 0.69, 0.69, x = 1 }, { 64, 72, 192, 200, 0.70, 0.69, x = 1 }, { 64, 72, 240, 248, 0.69, 0.68, x = 1 },
        { 64, 72, 248, 256, 0.71, 0.71, x = 1 }, { 72, 80, 184, 192, 0.67, 0.61, x = 1 }, { 72, 80, 256, 264, 0.76, 0.76, x = 1 }, { 72, 80, 264, 272, 0.79, 0.79, x = 1 }, { 72, 80, 272, 280, 0.80, 0.80, x = 1 },
        { 80, 88, 176, 184, 0.59, 0.53, x = 1 }, { 80, 88, 184, 192, 0.61, 0.52, x = 1 }, { 80, 88, 272, 280, 0.80, 0.80, x = 1 }, { 80, 88, 280, 288, 0.80, 0.80, x = 1 }, { 80, 88, 288, 296, 0.80, 0.80, x = 1 },
        { 88, 96, 176, 184, 0.52, 0.48, x = 1 }, { 88, 96, 208, 216, 0.52, 0.46, x = 1 }, { 88, 96, 216, 224, 0.54, 0.47, x = 1 }, { 88, 96, 224, 232, 0.56, 0.49, x = 1 }, { 88, 96, 296, 304, 0.80, 0.79, x = 1 },
        { 88, 96, 304, 312, 0.79, 0.78, x = 1 }, { 88, 96, 312, 320, 0.77, 0.75, x = 1 }, { 96, 104, 168, 176, 0.50, 0.48, x = 1 }, { 96, 104, 176, 184, 0.48, 0.47, x = 1 }, { 96, 104, 200, 208, 0.46, 0.45, x = 1 },
        { 96, 104, 208, 216, 0.46, 0.45, x = 1 }, { 96, 104, 232, 240, 0.51, 0.47, x = 1 }, { 96, 104, 312, 320, 0.75, 0.69, x = 1 }, { 96, 104, 320, 328, 0.71, 0.66, x = 1 }, { 104, 112, 168, 176, 0.48, 0.48, x = 1 },
        { 104, 112, 192, 200, 0.45, 0.45, x = 1 }, { 104, 112, 200, 208, 0.45, 0.45, x = 1 }, { 104, 112, 240, 248, 0.47, 0.43, x = 1 }, { 104, 112, 248, 256, 0.48, 0.41, x = 1 }, { 104, 112, 320, 328, 0.65, 0.58, x = 1 },
        { 104, 112, 328, 336, 0.67, 0.66, x = 1 }, { 112, 120, 160, 168, 0.50, 0.51, x = 1 }, { 112, 120, 168, 176, 0.48, 0.49, x = 1 }, { 112, 120, 192, 200, 0.45, 0.45, x = 1 }, { 112, 120, 248, 256, 0.40, 0.37, x = 1 },
        { 112, 120, 256, 264, 0.39, 0.36, x = 1 }, { 112, 120, 328, 336, 0.66, 0.65, x = 1 }, { 112, 120, 336, 344, 0.75, 0.77, x = 1 }, { 120, 128, 160, 168, 0.51, 0.54, x = 1 }, { 120, 128, 192, 200, 0.45, 0.46, x = 1 },
        { 120, 128, 200, 208, 0.45, 0.46, x = 1 }, { 120, 128, 256, 264, 0.36, 0.35, x = 1 }, { 120, 128, 264, 272, 0.36, 0.35, x = 1 }, { 120, 128, 344, 352, 0.83, 0.84, x = 1 }, { 128, 136, 152, 160, 0.55, 0.57, x = 1 },
        { 128, 136, 200, 208, 0.46, 0.48, x = 1 }, { 128, 136, 208, 216, 0.45, 0.47, x = 1 }, { 128, 136, 272, 280, 0.35, 0.35, x = 1 }, { 128, 136, 344, 352, 0.84, 0.84, x = 1 }, { 128, 136, 352, 360, 0.85, 0.85, x = 1 },
        { 136, 144, 152, 160, 0.57, 0.59, x = 1 }, { 136, 144, 208, 216, 0.47, 0.51, x = 1 }, { 136, 144, 216, 224, 0.46, 0.48, x = 1 }, { 136, 144, 224, 232, 0.44, 0.46, x = 1 }, { 136, 144, 232, 240, 0.41, 0.42, x = 1 },
        { 136, 144, 280, 288, 0.34, 0.33, x = 1 }, { 136, 144, 288, 296, 0.30, 0.25, x = 1 }, { 136, 144, 296, 304, 0.22, 0.18, x = 1 }, { 136, 144, 352, 360, 0.85, 0.85, x = 1 }, { 144, 152, 144, 152, 0.58, 0.59, x = 1 },
        { 144, 152, 152, 160, 0.59, 0.59, x = 1 }, { 144, 152, 232, 240, 0.42, 0.46, x = 1 }, { 144, 152, 240, 248, 0.39, 0.43, x = 1 }, { 144, 152, 296, 304, 0.18, 0.16, x = 1 }, { 144, 152, 304, 312, 0.16, 0.15, x = 1 },
        { 144, 152, 352, 360, 0.85, 0.82, x = 1 }, { 144, 152, 360, 368, 0.85, 0.84, x = 1 }, { 152, 160, 152, 160, 0.59, 0.60, x = 1 }, { 152, 160, 240, 248, 0.44, 0.48, x = 1 }, { 152, 160, 248, 256, 0.41, 0.47, x = 1 },
        { 152, 160, 304, 312, 0.15, 0.15, x = 1 }, { 152, 160, 320, 328, 0.16, 0.15, x = 1 }, { 152, 160, 328, 336, 0.19, 0.16, x = 1 }, { 152, 160, 336, 344, 0.40, 0.25, x = 1 }, { 152, 160, 344, 352, 0.71, 0.53, x = 1 },
        { 152, 160, 352, 360, 0.82, 0.75, x = 1 }, { 152, 160, 360, 368, 0.84, 0.83, x = 1 }, { 152, 160, 368, 376, 0.85, 0.85, x = 1 }, { 160, 168, 160, 168, 0.60, 0.60, x = 1 }, { 160, 168, 168, 176, 0.60, 0.60, x = 1 },
        { 160, 168, 176, 184, 0.60, 0.60, x = 1 }, { 160, 168, 184, 192, 0.60, 0.60, x = 1 }, { 160, 168, 192, 200, 0.60, 0.60, x = 1 }, { 160, 168, 248, 256, 0.47, 0.50, x = 1 }, { 160, 168, 304, 312, 0.15, 0.15, x = 1 },
        { 160, 168, 320, 328, 0.15, 0.15, x = 1 }, { 168, 176, 192, 200, 0.60, 0.60, x = 1 }, { 168, 176, 200, 208, 0.59, 0.59, x = 1 }, { 168, 176, 208, 216, 0.57, 0.57, x = 1 }, { 168, 176, 216, 224, 0.53, 0.52, x = 1 },
        { 168, 176, 248, 256, 0.50, 0.50, x = 1 }, { 168, 176, 304, 312, 0.15, 0.16, x = 1 }, { 168, 176, 312, 320, 0.15, 0.15, x = 1 }, { 168, 176, 320, 328, 0.15, 0.15, x = 1 }, { 176, 184, 216, 224, 0.52, 0.52, x = 1 },
        { 176, 184, 224, 232, 0.50, 0.50, x = 1 }, { 176, 184, 248, 256, 0.50, 0.50, x = 1 }, { 176, 184, 304, 312, 0.16, 0.16, x = 1 }, { 176, 184, 312, 320, 0.15, 0.16, x = 1 }, { 184, 192, 232, 240, 0.50, 0.50, x = 1 },
        { 184, 192, 240, 248, 0.50, 0.50, x = 1 }, { 184, 192, 248, 256, 0.50, 0.50, x = 1 }, { 184, 192, 304, 312, 0.17, 0.17, x = 1 }, { 184, 192, 312, 320, 0.16, 0.17, x = 1 }, { 192, 200, 240, 248, 0.50, 0.50, x = 1 },
        { 192, 200, 248, 256, 0.50, 0.50, x = 1 }, { 192, 200, 304, 312, 0.17, 0.16, x = 1 }, { 200, 208, 296, 304, 0.16, -0.01, x = 1 }, { 200, 208, 304, 312, 0.15, 0.08, x = 1 }, { 208, 216, 296, 304, -0.14, -0.32, x = 1 },
        { 208, 216, 304, 312, 0.02, -0.23, x = 1 }, { 216, 224, 296, 304, -0.31, -0.28, x = 1 }, { 216, 224, 304, 312, -0.23, -0.40, x = 1 }, { 224, 232, 296, 304, -0.27, -0.19, x = 1 }, { 224, 232, 304, 312, -0.41, -0.42, x = 1 },
        { 232, 240, 296, 304, -0.17, -0.13, x = 1 }, { 232, 240, 304, 312, -0.42, -0.41, x = 1 }, { 240, 248, 296, 304, -0.11, 0.02, x = 1 }, { 248, 256, 288, 296, 0.05, -0.13, x = 1 }, { 248, 256, 296, 304, -0.00, -0.40, x = 1 },
        { 256, 264, 232, 240, 0.48, 0.49, x = 1 }, { 256, 264, 240, 248, 0.46, 0.47, x = 1 }, { 256, 264, 248, 256, 0.40, 0.41, x = 1 }, { 256, 264, 256, 264, 0.30, 0.33, x = 1 }, { 256, 264, 280, 288, 0.06, -0.32, x = 1 },
        { 256, 264, 288, 296, -0.24, -0.38, x = 1 }, { 264, 272, 224, 232, 0.50, 0.50, x = 1 }, { 264, 272, 232, 240, 0.49, 0.49, x = 1 }, { 264, 272, 256, 264, 0.34, 0.19, x = 1 }, { 264, 272, 264, 272, 0.25, 0.29, x = 1 },
        { 264, 272, 272, 280, -0.19, 0.02, x = 1 }, { 264, 272, 280, 288, -0.33, -0.21, x = 1 }, { 264, 272, 288, 296, -0.36, 0.01, x = 1 }, { 272, 280, 216, 224, 0.50, 0.50, x = 1 }, { 272, 280, 224, 232, 0.50, 0.50, x = 1 },
        { 272, 280, 264, 272, 0.27, -0.10, x = 1 }, { 272, 280, 272, 280, 0.13, 0.36, x = 1 }, { 272, 280, 280, 288, -0.14, 0.38, x = 1 }, { 280, 288, 208, 216, 0.50, 0.49, x = 1 }, { 280, 288, 216, 224, 0.50, 0.49, x = 1 },
        { 280, 288, 264, 272, -0.12, -0.08, x = 1 }, { 280, 288, 272, 280, 0.37, 0.42, x = 1 }, { 280, 288, 280, 288, 0.40, 0.46, x = 1 }, { 288, 296, 200, 208, 0.48, 0.45, x = 1 }, { 288, 296, 208, 216, 0.49, 0.45, x = 1 },
        { 288, 296, 256, 264, 0.01, -0.27, x = 1 }, { 288, 296, 264, 272, -0.03, 0.23, x = 1 }, { 288, 296, 272, 280, 0.43, 0.45, x = 1 }, { 288, 296, 280, 288, 0.47, 0.49, x = 1 }, { 296, 304, 192, 200, 0.44, 0.41, x = 1 },
        { 296, 304, 256, 264, -0.27, 0.06, x = 1 }, { 296, 304, 272, 280, 0.46, 0.47, x = 1 }, { 296, 304, 280, 288, 0.49, 0.50, x = 1 }, { 304, 312, 192, 200, 0.40, 0.37, x = 1 }, { 304, 312, 248, 256, -0.36, -0.29, x = 1 },
        { 304, 312, 264, 272, 0.33, 0.33, x = 1 }, { 304, 312, 272, 280, 0.47, 0.47, x = 1 }, { 304, 312, 280, 288, 0.50, 0.50, x = 1 }, { 312, 320, 192, 200, 0.37, 0.39, x = 1 }, { 312, 320, 240, 248, -0.37, -0.37, x = 1 },
        { 312, 320, 248, 256, -0.24, 0.04, x = 1 }, { 312, 320, 264, 272, 0.33, 0.33, x = 1 }, { 312, 320, 272, 280, 0.47, 0.47, x = 1 }, { 320, 328, 192, 200, 0.40, 0.45, x = 1 }, { 320, 328, 240, 248, -0.36, -0.35, x = 1 },
        { 320, 328, 256, 264, 0.16, 0.18, x = 1 }, { 320, 328, 264, 272, 0.33, 0.33, x = 1 }, { 320, 328, 272, 280, 0.47, 0.46, x = 1 }, { 328, 336, 192, 200, 0.46, 0.49, x = 1 }, { 328, 336, 240, 248, -0.34, -0.28, x = 1 },
        { 328, 336, 256, 264, 0.19, 0.23, x = 1 }, { 328, 336, 264, 272, 0.33, 0.34, x = 1 }, { 328, 336, 328, 336, 0.52, 0.54, x = 1 }, { 328, 336, 336, 344, 0.54, 0.54, x = 1 }, { 328, 336, 344, 352, 0.54, 0.55, x = 1 },
        { 336, 344, 88, 96, 0.60, 0.60, x = 1 }, { 336, 344, 192, 200, 0.49, 0.50, x = 1 }, { 336, 344, 200, 208, 0.47, 0.49, x = 1 }, { 336, 344, 240, 248, -0.27, -0.11, x = 1 }, { 336, 344, 256, 264, 0.23, 0.29, x = 1 },
        { 336, 344, 264, 272, 0.35, 0.38, x = 1 }, { 336, 344, 320, 328, 0.52, 0.53, x = 1 }, { 336, 344, 328, 336, 0.54, 0.54, x = 1 }, { 336, 344, 336, 344, 0.55, 0.55, x = 1 }, { 336, 344, 344, 352, 0.55, 0.55, x = 1 },
        { 344, 352, 88, 96, 0.60, 0.60, x = 1 }, { 344, 352, 96, 104, 0.60, 0.60, x = 1 }, { 344, 352, 104, 112, 0.60, 0.60, x = 1 }, { 344, 352, 200, 208, 0.50, 0.50, x = 1 }, { 344, 352, 240, 248, -0.09, 0.01, x = 1 },
        { 344, 352, 256, 264, 0.30, 0.37, x = 1 }, { 344, 352, 264, 272, 0.39, 0.43, x = 1 }, { 344, 352, 312, 320, 0.51, 0.52, x = 1 }, { 344, 352, 320, 328, 0.53, 0.54, x = 1 }, { 344, 352, 328, 336, 0.54, 0.55, x = 1 },
        { 344, 352, 336, 344, 0.55, 0.55, x = 1 }, { 344, 352, 344, 352, 0.55, 0.55, x = 1 }, { 352, 360, 104, 112, 0.60, 0.60, x = 1 }, { 352, 360, 112, 120, 0.60, 0.59, x = 1 }, { 352, 360, 120, 128, 0.59, 0.58, x = 1 },
        { 352, 360, 200, 208, 0.50, 0.50, x = 1 }, { 352, 360, 232, 240, -0.14, -0.11, x = 1 }, { 352, 360, 256, 264, 0.38, 0.42, x = 1 }, { 352, 360, 264, 272, 0.44, 0.47, x = 1 }, { 352, 360, 296, 304, 0.50, 0.50, x = 1 },
        { 352, 360, 304, 312, 0.50, 0.50, x = 1 }, { 352, 360, 312, 320, 0.52, 0.52, x = 1 }, { 352, 360, 320, 328, 0.54, 0.54, x = 1 }, { 352, 360, 336, 344, 0.55, 0.55, x = 1 }, { 352, 360, 344, 352, 0.55, 0.55, x = 1 },
        { 360, 368, 120, 128, 0.58, 0.56, x = 1 }, { 360, 368, 128, 136, 0.56, 0.55, x = 1 }, { 360, 368, 136, 144, 0.55, 0.55, x = 1 }, { 360, 368, 200, 208, 0.50, 0.50, x = 1 }, { 360, 368, 232, 240, -0.11, -0.15, x = 1 },
        { 360, 368, 264, 272, 0.47, 0.48, x = 1 }, { 360, 368, 272, 280, 0.49, 0.50, x = 1 }, { 360, 368, 288, 296, 0.50, 0.50, x = 1 }, { 360, 368, 296, 304, 0.50, 0.50, x = 1 }, { 360, 368, 304, 312, 0.50, 0.50, x = 1 },
        { 360, 368, 336, 344, 0.55, 0.55, x = 1 }, { 360, 368, 344, 352, 0.55, 0.55, x = 1 }, { 368, 376, 136, 144, 0.55, 0.55, x = 1 }, { 368, 376, 144, 152, 0.55, 0.55, x = 1 }, { 368, 376, 200, 208, 0.50, 0.49, x = 1 },
        { 368, 376, 232, 240, -0.16, -0.24, x = 1 }, { 368, 376, 272, 280, 0.50, 0.50, x = 1 }, { 368, 376, 280, 288, 0.50, 0.50, x = 1 }, { 368, 376, 288, 296, 0.50, 0.50, x = 1 }, { 368, 376, 296, 304, 0.50, 0.50, x = 1 },
        { 368, 376, 336, 344, 0.55, 0.55, x = 1 }, { 368, 376, 344, 352, 0.55, 0.55, x = 1 }, { 376, 384, 144, 152, 0.55, 0.55, x = 1 }, { 376, 384, 152, 160, 0.55, 0.55, x = 1 }, { 376, 384, 160, 168, 0.55, 0.55, x = 1 },
        { 376, 384, 168, 176, 0.54, 0.54, x = 1 }, { 376, 384, 176, 184, 0.51, 0.52, x = 1 }, { 376, 384, 192, 200, 0.50, 0.49, x = 1 }, { 376, 384, 200, 208, 0.49, 0.46, x = 1 }, { 376, 384, 232, 240, -0.25, -0.33, x = 1 },
        { 376, 384, 240, 248, -0.03, 0.01, x = 1 }, { 376, 384, 248, 256, 0.28, 0.20, x = 1 }, { 376, 384, 256, 264, 0.40, 0.33, x = 1 }, { 376, 384, 264, 272, 0.48, 0.46, x = 1 }, { 376, 384, 272, 280, 0.50, 0.50, x = 1 },
        { 376, 384, 280, 288, 0.50, 0.50, x = 1 }, { 376, 384, 336, 344, 0.55, 0.55, x = 1 }, { 376, 384, 344, 352, 0.55, 0.55, x = 1 }, { 384, 392, 176, 184, 0.52, 0.51, x = 1 }, { 384, 392, 184, 192, 0.50, 0.48, x = 1 },
        { 384, 392, 232, 240, -0.33, -0.36, x = 1 }, { 384, 392, 240, 248, 0.01, -0.23, x = 1 }, { 384, 392, 336, 344, 0.54, 0.54, x = 1 }, { 384, 392, 344, 352, 0.55, 0.54, x = 1 }, { 392, 400, 232, 240, -0.36, -0.37, x = 1 },
        { 392, 400, 336, 344, 0.54, 0.53, x = 1 }, { 392, 400, 344, 352, 0.54, 0.54, x = 1 }, { 400, 408, 232, 240, -0.37, -0.37, x = 1 }, { 400, 408, 336, 344, 0.53, 0.52, x = 1 }, { 400, 408, 344, 352, 0.54, 0.53, x = 1 },
        { 408, 416, 232, 240, -0.37, -0.37, x = 1 }, { 408, 416, 336, 344, 0.52, 0.52, x = 1 }, { 408, 416, 344, 352, 0.53, 0.53, x = 1 }, { 416, 424, 232, 240, -0.37, -0.34, x = 1 }, { 416, 424, 240, 248, -0.29, -0.31, x = 1 },
        { 416, 424, 336, 344, 0.52, 0.52, x = 1 }, { 416, 424, 344, 352, 0.53, 0.54, x = 1 }, { 416, 424, 352, 360, 0.54, 0.54, x = 1 }, { 424, 432, 232, 240, -0.33, -0.05, x = 1 }, { 424, 432, 240, 248, -0.31, -0.25, x = 1 },
        { 424, 432, 344, 352, 0.54, 0.54, x = 1 }, { 424, 432, 352, 360, 0.54, 0.55, x = 1 }, { 432, 440, 232, 240, -0.01, 0.36, x = 1 }, { 432, 440, 240, 248, -0.24, -0.09, x = 1 }, { 432, 440, 344, 352, 0.54, 0.55, x = 1 },
        { 432, 440, 352, 360, 0.55, 0.55, x = 1 }, { 432, 440, 360, 368, 0.55, 0.55, x = 1 }, { 440, 448, 240, 248, -0.08, 0.02, x = 1 }, { 440, 448, 248, 256, 0.03, -0.04, x = 1 }, { 440, 448, 344, 352, 0.55, 0.55, x = 1 },
        { 440, 448, 352, 360, 0.55, 0.55, x = 1 }, { 440, 448, 360, 368, 0.55, 0.55, x = 1 }, { 440, 448, 368, 376, 0.55, 0.55, x = 1 }, { 448, 456, 248, 256, -0.04, -0.03, x = 1 }, { 448, 456, 344, 352, 0.55, 0.55, x = 1 },
        { 448, 456, 352, 360, 0.55, 0.55, x = 1 }, { 448, 456, 360, 368, 0.55, 0.55, x = 1 }, { 448, 456, 368, 376, 0.55, 0.55, x = 1 }, { 448, 456, 376, 384, 0.55, 0.55, x = 1 }, { 456, 464, 248, 256, -0.03, 0.05, x = 1 },
        { 456, 464, 256, 264, -0.06, -0.12, x = 1 }, { 456, 464, 352, 360, 0.55, 0.55, x = 1 }, { 456, 464, 360, 368, 0.55, 0.55, x = 1 }, { 456, 464, 368, 376, 0.55, 0.55, x = 1 }, { 456, 464, 376, 384, 0.55, 0.55, x = 1 },
        { 464, 472, 256, 264, -0.12, 0.16, x = 1 }, { 464, 472, 264, 272, -0.11, -0.22, x = 1 }, { 472, 480, 264, 272, -0.22, 0.16, x = 1 }, { 480, 488, 264, 272, 0.16, 0.09, x = 1 }, { 480, 488, 272, 280, 0.13, -0.31, x = 1 },
        { 488, 496, 272, 280, -0.33, -0.00, x = 1 }, { 488, 496, 280, 288, -0.28, -0.38, x = 1 }, { 496, 504, 272, 280, 0.02, -0.23, x = 1 }, { 496, 504, 280, 288, -0.38, -0.33, x = 1 }, { 496, 504, 400, 408, 0.80, 0.80, x = 1 },
        { 496, 504, 408, 416, 0.78, 0.77, x = 1 }, { 496, 504, 416, 424, 0.73, 0.72, x = 1 }, { 504, 512, 280, 288, -0.34, -0.28, x = 1 }, { 504, 512, 288, 296, -0.27, -0.17, x = 1 }, { 504, 512, 392, 400, 0.80, 0.80, x = 1 },
        { 504, 512, 400, 408, 0.80, 0.80, x = 1 }, { 504, 512, 416, 424, 0.72, 0.71, x = 1 }, { 504, 512, 424, 432, 0.70, 0.70, x = 1 }, { 512, 520, 280, 288, -0.25, -0.05, x = 1 }, { 512, 520, 288, 296, -0.14, -0.13, x = 1 },
        { 512, 520, 296, 304, 0.04, 0.08, x = 1 }, { 512, 520, 304, 312, -0.05, -0.31, x = 1 }, { 512, 520, 384, 392, 0.75, 0.64, x = 1 }, { 512, 520, 392, 400, 0.80, 0.79, x = 1 }, { 512, 520, 432, 440, 0.70, 0.71, x = 1 },
        { 520, 528, 288, 296, -0.10, 0.49, x = 1 }, { 520, 528, 304, 312, -0.34, 0.01, x = 1 }, { 520, 528, 312, 320, -0.24, -0.15, x = 1 }, { 520, 528, 320, 328, 0.05, -0.19, x = 1 }, { 520, 528, 328, 336, 0.08, 0.07, x = 1 },
        { 520, 528, 336, 344, 0.12, -0.19, x = 1 }, { 520, 528, 344, 352, 0.07, -0.34, x = 1 }, { 520, 528, 352, 360, -0.16, -0.19, x = 1 }, { 520, 528, 360, 368, -0.23, 0.03, x = 1 }, { 520, 528, 368, 376, -0.01, -0.25, x = 1 },
        { 520, 528, 376, 384, 0.23, -0.20, x = 1 }, { 520, 528, 384, 392, 0.62, 0.58, x = 1 }, { 520, 528, 440, 448, 0.80, 0.90, x = 1 }, { 528, 536, 280, 288, 0.80, 1.07, x = 1 }, { 528, 536, 288, 296, 0.64, 1.01, x = 1 },
        { 528, 536, 376, 384, -0.16, 0.49, x = 1 }, { 528, 536, 384, 392, 0.62, 0.84, x = 1 }, { 528, 536, 448, 456, 1.03, 1.04, x = 1 }, { 528, 536, 456, 464, 1.05, 1.05, x = 1 }, { 536, 544, 280, 288, 1.11, 0.47, x = 1 },
        { 536, 544, 376, 384, 0.57, 0.90, x = 1 }, { 536, 544, 384, 392, 0.87, 0.98, x = 1 }, { 536, 544, 392, 400, 1.01, 1.04, x = 1 }, { 536, 544, 408, 416, 1.09, 1.10, x = 1 }, { 536, 544, 416, 424, 1.06, 1.09, x = 1 },
        { 536, 544, 424, 432, 0.97, 1.03, x = 1 }, { 536, 544, 432, 440, 0.92, 0.96, x = 1 }, { 536, 544, 440, 448, 0.99, 0.99, x = 1 }, { 536, 544, 448, 456, 1.04, 1.02, x = 1 }, { 536, 544, 456, 464, 1.05, 1.03, x = 1 },
        { 536, 544, 464, 472, 1.03, 0.95, x = 1 }, { 536, 544, 472, 480, 0.87, 0.68, x = 1 }, { 536, 544, 480, 488, 0.69, 0.55, x = 1 }, { 536, 544, 488, 496, 0.83, 0.66, x = 1 }, { 536, 544, 496, 504, 0.98, 0.93, x = 1 },
        { 536, 544, 504, 512, 1.00, 0.99, x = 1 }, { 536, 544, 568, 576, 0.30, 0.30, x = 1 }, { 536, 544, 576, 584, 0.30, 0.30, x = 1 }, { 544, 552, 280, 288, 0.14, 0.10, x = 1 }, { 544, 552, 288, 296, 1.19, 1.20, x = 1 },
        { 544, 552, 376, 384, 0.93, 0.99, x = 1 }, { 544, 552, 392, 400, 1.04, 1.03, x = 1 }, { 544, 552, 400, 408, 1.09, 1.07, x = 1 }, { 544, 552, 408, 416, 1.10, 1.09, x = 1 }, { 544, 552, 464, 472, 0.93, 0.75, x = 1 },
        { 544, 552, 472, 480, 0.65, 0.55, x = 1 }, { 544, 552, 480, 488, 0.53, 0.51, x = 1 }, { 544, 552, 488, 496, 0.63, 0.54, x = 1 }, { 544, 552, 504, 512, 0.98, 0.90, x = 1 }, { 544, 552, 512, 520, 0.91, 0.80, x = 1 },
        { 544, 552, 544, 552, 0.41, 0.42, x = 1 }, { 544, 552, 552, 560, 0.34, 0.36, x = 1 }, { 544, 552, 560, 568, 0.30, 0.31, x = 1 }, { 544, 552, 576, 584, 0.30, 0.29, x = 1 }, { 544, 552, 584, 592, 0.29, 0.27, x = 1 },
        { 552, 560, 288, 296, 1.20, 1.20, x = 1 }, { 552, 560, 296, 304, 1.19, 1.19, x = 1 }, { 552, 560, 304, 312, 1.18, 1.19, x = 1 }, { 552, 560, 312, 320, 1.19, 1.20, x = 1 }, { 552, 560, 376, 384, 0.99, 0.99, x = 1 },
        { 552, 560, 384, 392, 1.00, 1.00, x = 1 }, { 552, 560, 392, 400, 1.02, 1.01, x = 1 }, { 552, 560, 400, 408, 1.03, 0.99, x = 1 }, { 552, 560, 488, 496, 0.53, 0.53, x = 1 }, { 552, 560, 496, 504, 0.72, 0.65, x = 1 },
        { 552, 560, 504, 512, 0.88, 0.82, x = 1 }, { 552, 560, 512, 520, 0.78, 0.83, x = 1 }, { 552, 560, 520, 528, 0.53, 0.66, x = 1 }, { 552, 560, 528, 536, 0.42, 0.46, x = 1 }, { 552, 560, 536, 544, 0.41, 0.42, x = 1 },
        { 552, 560, 544, 552, 0.42, 0.44, x = 1 }, { 552, 560, 584, 592, 0.27, 0.25, x = 1 }, { 552, 560, 592, 600, 0.26, 0.25, x = 1 }, { 560, 568, 320, 328, 1.19, 1.19, x = 1 }, { 560, 568, 376, 384, 0.99, 0.98, x = 1 },
        { 560, 568, 384, 392, 1.00, 0.99, x = 1 }, { 560, 568, 408, 416, 1.04, 0.88, x = 1 }, { 560, 568, 512, 520, 0.85, 0.95, x = 1 }, { 560, 568, 592, 600, 0.25, 0.25, x = 1 }, { 568, 576, 320, 328, 1.19, 1.17, x = 1 },
        { 568, 576, 328, 336, 1.16, 1.15, x = 1 }, { 568, 576, 376, 384, 0.98, 0.96, x = 1 }, { 568, 576, 384, 392, 0.99, 0.96, x = 1 }, { 568, 576, 416, 424, 0.59, 0.27, x = 1 }, { 568, 576, 520, 528, 0.96, 0.98, x = 1 },
        { 568, 576, 576, 584, 0.26, 0.26, x = 1 }, { 568, 576, 584, 592, 0.25, 0.25, x = 1 }, { 568, 576, 592, 600, 0.25, 0.25, x = 1 }, { 576, 584, 328, 336, 1.14, 1.12, x = 1 }, { 576, 584, 376, 384, 0.96, 0.96, x = 1 },
        { 576, 584, 384, 392, 0.95, 0.91, x = 1 }, { 576, 584, 416, 424, 0.24, 0.14, x = 1 }, { 576, 584, 424, 432, 0.09, 0.11, x = 1 }, { 576, 584, 520, 528, 0.98, 0.86, x = 1 }, { 576, 584, 560, 568, 0.40, 0.43, x = 1 },
        { 576, 584, 568, 576, 0.31, 0.36, x = 1 }, { 576, 584, 576, 584, 0.26, 0.29, x = 1 }, { 584, 592, 336, 344, 1.10, 1.14, x = 1 }, { 584, 592, 376, 384, 0.96, 1.00, x = 1 }, { 584, 592, 384, 392, 0.91, 0.92, x = 1 },
        { 584, 592, 432, 440, 0.10, 0.10, x = 1 }, { 584, 592, 520, 528, 0.81, 0.46, x = 1 }, { 584, 592, 528, 536, 0.59, 0.25, x = 1 }, { 584, 592, 544, 552, 0.35, 0.27, x = 1 }, { 584, 592, 552, 560, 0.42, 0.43, x = 1 },
        { 584, 592, 560, 568, 0.44, 0.52, x = 1 }, { 592, 600, 336, 344, 1.15, 1.18, x = 1 }, { 592, 600, 344, 352, 1.16, 1.19, x = 1 }, { 592, 600, 368, 376, 1.09, 1.14, x = 1 }, { 592, 600, 384, 392, 0.93, 0.97, x = 1 },
        { 592, 600, 440, 448, 0.10, 0.11, x = 1 }, { 592, 600, 448, 456, 0.13, 0.13, x = 1 }, { 592, 600, 528, 536, 0.22, 0.17, x = 1 }, { 592, 600, 536, 544, 0.17, 0.18, x = 1 }, { 592, 600, 544, 552, 0.27, 0.40, x = 1 },
        { 600, 608, 344, 352, 1.19, 1.20, x = 1 }, { 600, 608, 360, 368, 1.18, 1.19, x = 1 }, { 600, 608, 368, 376, 1.15, 1.16, x = 1 }, { 600, 608, 384, 392, 0.98, 1.00, x = 1 }, { 600, 608, 448, 456, 0.13, 0.14, x = 1 },
        { 600, 608, 456, 464, 0.15, 0.14, x = 1 }, { 600, 608, 464, 472, 0.14, 0.12, x = 1 }, { 600, 608, 528, 536, 0.18, 0.35, x = 1 }, { 600, 608, 536, 544, 0.21, 0.57, x = 1 }, { 608, 616, 352, 360, 1.20, 1.20, x = 1 },
        { 608, 616, 360, 368, 1.20, 1.20, x = 1 }, { 608, 616, 392, 400, 0.99, 1.00, x = 1 }, { 608, 616, 464, 472, 0.11, 0.11, x = 1 }, { 608, 616, 472, 480, 0.10, 0.10, x = 1 }, { 608, 616, 480, 488, 0.10, 0.10, x = 1 },
        { 608, 616, 512, 520, 0.31, 0.39, x = 1 }, { 608, 616, 520, 528, 0.33, 0.52, x = 1 }, { 608, 616, 536, 544, 0.66, 0.90, x = 1 }, { 608, 616, 544, 552, 0.90, 0.98, x = 1 }, { 616, 624, 392, 400, 1.00, 1.00, x = 1 },
        { 616, 624, 480, 488, 0.10, 0.10, x = 1 }, { 616, 624, 488, 496, 0.10, 0.10, x = 1 }, { 616, 624, 496, 504, 0.12, 0.12, x = 1 }, { 616, 624, 504, 512, 0.20, 0.21, x = 1 }, { 616, 624, 512, 520, 0.39, 0.42, x = 1 },
        { 616, 624, 544, 552, 0.98, 0.95, x = 1 }, { 624, 632, 392, 400, 1.00, 1.00, x = 1 }, { 624, 632, 544, 552, 0.95, 0.91, x = 1 }, { 624, 632, 552, 560, 0.94, 0.92, x = 1 }, { 632, 640, 392, 400, 1.00, 0.99, x = 1 },
        { 632, 640, 400, 408, 1.00, 0.98, x = 1 }, { 632, 640, 552, 560, 0.91, 0.91, x = 1 }, { 632, 640, 560, 568, 0.93, 0.94, x = 1 }, { 632, 640, 568, 576, 0.94, 0.95, x = 1 }, { 640, 648, 400, 408, 0.98, 0.94, x = 1 },
        { 640, 648, 576, 584, 0.95, 0.95, x = 1 }, { 640, 648, 584, 592, 0.95, 0.95, x = 1 }, { 648, 656, 280, 288, 0.70, 0.70, x = 1 }, { 648, 656, 288, 296, 0.70, 0.70, x = 1 }, { 648, 656, 296, 304, 0.70, 0.70, x = 1 },
        { 648, 656, 304, 312, 0.70, 0.70, x = 1 }, { 648, 656, 312, 320, 0.70, 0.70, x = 1 }, { 648, 656, 400, 408, 0.93, 0.87, x = 1 }, { 648, 656, 584, 592, 0.95, 0.95, x = 1 }, { 656, 664, 256, 264, 0.70, 0.70, x = 1 },
        { 656, 664, 264, 272, 0.70, 0.70, x = 1 }, { 656, 664, 272, 280, 0.70, 0.70, x = 1 }, { 656, 664, 312, 320, 0.70, 0.70, x = 1 }, { 656, 664, 320, 328, 0.71, 0.72, x = 1 }, { 656, 664, 400, 408, 0.86, 0.84, x = 1 },
        { 656, 664, 584, 592, 0.95, 0.94, x = 1 }, { 664, 672, 248, 256, 0.70, 0.70, x = 1 }, { 664, 672, 256, 264, 0.70, 0.70, x = 1 }, { 664, 672, 320, 328, 0.72, 0.72, x = 1 }, { 664, 672, 328, 336, 0.75, 0.75, x = 1 },
        { 664, 672, 408, 416, 0.83, 0.84, x = 1 }, { 664, 672, 584, 592, 0.94, 0.92, x = 1 }, { 664, 672, 592, 600, 0.93, 0.91, x = 1 }, { 672, 680, 248, 256, 0.70, 0.70, x = 1 }, { 672, 680, 328, 336, 0.75, 0.75, x = 1 },
        { 672, 680, 336, 344, 0.77, 0.76, x = 1 }, { 672, 680, 408, 416, 0.85, 0.85, x = 1 }, { 672, 680, 592, 600, 0.91, 0.90, x = 1 }, { 680, 688, 248, 256, 0.70, 0.70, x = 1 }, { 680, 688, 336, 344, 0.76, 0.75, x = 1 },
        { 680, 688, 408, 416, 0.85, 0.85, x = 1 }, { 680, 688, 592, 600, 0.90, 0.90, x = 1 }, { 688, 696, 248, 256, 0.70, 0.70, x = 1 }, { 688, 696, 256, 264, 0.70, 0.70, x = 1 }, { 688, 696, 344, 352, 0.75, 0.75, x = 1 },
        { 688, 696, 408, 416, 0.85, 0.85, x = 1 }, { 688, 696, 592, 600, 0.90, 0.90, x = 1 }, { 696, 704, 256, 264, 0.70, 0.70, x = 1 }, { 696, 704, 352, 360, 0.75, 0.75, x = 1 }, { 696, 704, 360, 368, 0.75, 0.75, x = 1 },
        { 696, 704, 400, 408, 0.85, 0.85, x = 1 }, { 696, 704, 408, 416, 0.85, 0.85, x = 1 }, { 696, 704, 592, 600, 0.90, 0.90, x = 1 }, { 704, 712, 256, 264, 0.70, 0.70, x = 1 }, { 704, 712, 264, 272, 0.70, 0.70, x = 1 },
        { 704, 712, 360, 368, 0.75, 0.75, x = 1 }, { 704, 712, 368, 376, 0.75, 0.75, x = 1 }, { 704, 712, 376, 384, 0.76, 0.76, x = 1 }, { 704, 712, 384, 392, 0.80, 0.78, x = 1 }, { 704, 712, 392, 400, 0.83, 0.82, x = 1 },
        { 704, 712, 400, 408, 0.85, 0.84, x = 1 }, { 704, 712, 592, 600, 0.90, 0.90, x = 1 }, { 712, 720, 264, 272, 0.70, 0.70, x = 1 }, { 712, 720, 592, 600, 0.90, 0.89, x = 1 }, { 720, 728, 256, 264, 0.70, 0.70, x = 1 },
        { 720, 728, 264, 272, 0.70, 0.70, x = 1 }, { 720, 728, 584, 592, 0.88, 0.86, x = 1 }, { 720, 728, 592, 600, 0.88, 0.86, x = 1 }, { 728, 736, 248, 256, 0.70, 0.70, x = 1 }, { 728, 736, 584, 592, 0.86, 0.85, x = 1 },
        { 736, 744, 232, 240, 0.70, 0.71, x = 1 }, { 736, 744, 240, 248, 0.70, 0.70, x = 1 }, { 736, 744, 576, 584, 0.85, 0.85, x = 1 }, { 744, 752, 224, 232, 0.72, 0.73, x = 1 }, { 744, 752, 568, 576, 0.85, 0.85, x = 1 },
        { 752, 760, 208, 216, 0.75, 0.75, x = 1 }, { 752, 760, 216, 224, 0.74, 0.75, x = 1 }, { 752, 760, 560, 568, 0.85, 0.85, x = 1 }, { 760, 768, 200, 208, 0.75, 0.75, x = 1 }, { 760, 768, 208, 216, 0.75, 0.75, x = 1 },
        { 760, 768, 552, 560, 0.84, 0.83, x = 1 }, { 760, 768, 560, 568, 0.85, 0.84, x = 1 }, { 768, 776, 192, 200, 0.75, 0.75, x = 1 }, { 768, 776, 200, 208, 0.75, 0.75, x = 1 }, { 768, 776, 544, 552, 0.79, 0.74, x = 1 },
        { 776, 784, 184, 192, 0.75, 0.75, x = 1 }, { 776, 784, 192, 200, 0.75, 0.75, x = 1 }, { 776, 784, 536, 544, 0.67, 0.63, x = 1 }, { 784, 792, 184, 192, 0.75, 0.75, x = 1 }, { 784, 792, 192, 200, 0.75, 0.75, x = 1 },
        { 784, 792, 528, 536, 0.61, 0.60, x = 1 }, { 784, 792, 536, 544, 0.63, 0.61, x = 1 }, { 792, 800, 192, 200, 0.75, 0.75, x = 1 }, { 792, 800, 200, 208, 0.75, 0.75, x = 1 }, { 792, 800, 208, 216, 0.75, 0.75, x = 1 },
        { 792, 800, 520, 528, 0.60, 0.60, x = 1 }, { 792, 800, 528, 536, 0.60, 0.60, x = 1 }, { 800, 808, 208, 216, 0.75, 0.75, x = 1 }, { 800, 808, 216, 224, 0.75, 0.75, x = 1 }, { 800, 808, 512, 520, 0.60, 0.60, x = 1 },
        { 808, 816, 216, 224, 0.75, 0.75, x = 1 }, { 808, 816, 344, 352, 0.60, 0.60, x = 1 }, { 808, 816, 352, 360, 0.60, 0.60, x = 1 }, { 808, 816, 360, 368, 0.60, 0.60, x = 1 }, { 808, 816, 368, 376, 0.60, 0.60, x = 1 },
        { 808, 816, 376, 384, 0.59, 0.58, x = 1 }, { 808, 816, 512, 520, 0.60, 0.60, x = 1 }, { 816, 824, 216, 224, 0.75, 0.75, x = 1 }, { 816, 824, 328, 336, 0.60, 0.60, x = 1 }, { 816, 824, 336, 344, 0.60, 0.60, x = 1 },
        { 816, 824, 376, 384, 0.58, 0.57, x = 1 }, { 816, 824, 384, 392, 0.56, 0.55, x = 1 }, { 816, 824, 392, 400, 0.55, 0.55, x = 1 }, { 816, 824, 512, 520, 0.60, 0.59, x = 1 }, { 816, 824, 520, 528, 0.60, 0.58, x = 1 },
        { 824, 832, 208, 216, 0.75, 0.76, x = 1 }, { 824, 832, 216, 224, 0.75, 0.75, x = 1 }, { 824, 832, 320, 328, 0.62, 0.64, x = 1 }, { 824, 832, 328, 336, 0.60, 0.61, x = 1 }, { 824, 832, 392, 400, 0.55, 0.55, x = 1 },
        { 824, 832, 400, 408, 0.55, 0.55, x = 1 }, { 824, 832, 520, 528, 0.58, 0.55, x = 1 }, { 832, 840, 208, 216, 0.76, 0.78, x = 1 }, { 832, 840, 304, 312, 0.69, 0.70, x = 1 }, { 832, 840, 312, 320, 0.68, 0.69, x = 1 },
        { 832, 840, 320, 328, 0.64, 0.66, x = 1 }, { 832, 840, 400, 408, 0.55, 0.55, x = 1 }, { 832, 840, 408, 416, 0.55, 0.55, x = 1 }, { 832, 840, 520, 528, 0.55, 0.55, x = 1 }, { 832, 840, 528, 536, 0.55, 0.55, x = 1 },
        { 840, 848, 200, 208, 0.79, 0.80, x = 1 }, { 840, 848, 288, 296, 0.70, 0.70, x = 1 }, { 840, 848, 296, 304, 0.70, 0.70, x = 1 }, { 840, 848, 304, 312, 0.70, 0.70, x = 1 }, { 840, 848, 408, 416, 0.55, 0.55, x = 1 },
        { 840, 848, 416, 424, 0.55, 0.55, x = 1 }, { 840, 848, 528, 536, 0.55, 0.55, x = 1 }, { 848, 856, 192, 200, 0.80, 0.80, x = 1 }, { 848, 856, 200, 208, 0.80, 0.80, x = 1 }, { 848, 856, 248, 256, 0.73, 0.73, x = 1 },
        { 848, 856, 256, 264, 0.71, 0.71, x = 1 }, { 848, 856, 264, 272, 0.70, 0.70, x = 1 }, { 848, 856, 272, 280, 0.70, 0.70, x = 1 }, { 848, 856, 280, 288, 0.70, 0.70, x = 1 }, { 848, 856, 288, 296, 0.70, 0.70, x = 1 },
        { 848, 856, 416, 424, 0.55, 0.54, x = 1 }, { 848, 856, 424, 432, 0.54, 0.52, x = 1 }, { 848, 856, 432, 440, 0.52, 0.50, x = 1 }, { 848, 856, 528, 536, 0.55, 0.55, x = 1 }, { 856, 864, 192, 200, 0.80, 0.80, x = 1 },
        { 856, 864, 200, 208, 0.80, 0.80, x = 1 }, { 856, 864, 208, 216, 0.80, 0.80, x = 1 }, { 856, 864, 216, 224, 0.80, 0.80, x = 1 }, { 856, 864, 224, 232, 0.79, 0.79, x = 1 }, { 856, 864, 232, 240, 0.77, 0.78, x = 1 },
        { 856, 864, 240, 248, 0.75, 0.76, x = 1 }, { 856, 864, 432, 440, 0.49, 0.47, x = 1 }, { 856, 864, 440, 448, 0.47, 0.46, x = 1 }, { 856, 864, 528, 536, 0.55, 0.55, x = 1 }, { 864, 872, 440, 448, 0.46, 0.45, x = 1 },
        { 864, 872, 520, 528, 0.55, 0.54, x = 1 }, { 872, 880, 440, 448, 0.45, 0.45, x = 1 }, { 872, 880, 520, 528, 0.54, 0.51, x = 1 }, { 880, 888, 440, 448, 0.45, 0.45, x = 1 }, { 880, 888, 448, 456, 0.45, 0.45, x = 1 },
        { 880, 888, 520, 528, 0.51, 0.46, x = 1 }, { 888, 896, 448, 456, 0.45, 0.45, x = 1 }, { 888, 896, 520, 528, 0.45, 0.42, x = 1 }, { 896, 904, 448, 456, 0.45, 0.45, x = 1 }, { 896, 904, 456, 464, 0.45, 0.45, x = 1 },
        { 896, 904, 520, 528, 0.42, 0.41, x = 1 }, { 904, 912, 456, 464, 0.45, 0.45, x = 1 }, { 904, 912, 520, 528, 0.40, 0.40, x = 1 }, { 912, 920, 456, 464, 0.45, 0.44, x = 1 }, { 912, 920, 464, 472, 0.44, 0.43, x = 1 },
        { 912, 920, 472, 480, 0.43, 0.42, x = 1 }, { 912, 920, 520, 528, 0.40, 0.40, x = 1 }, { 920, 928, 480, 488, 0.40, 0.40, x = 1 }, { 920, 928, 488, 496, 0.40, 0.40, x = 1 }, { 920, 928, 496, 504, 0.40, 0.40, x = 1 },
        { 920, 928, 504, 512, 0.40, 0.40, x = 1 }, { 920, 928, 512, 520, 0.40, 0.40, x = 1 }, { 920, 928, 520, 528, 0.40, 0.40, x = 1 },
        slope = true, up = { { 565.8, 595.2, 555.2, 509.6 }, { 791.8, 528.9, 729.3, 584.2 } },
    },
    -- 로데론폐허 (2026-12-31 · 높이는 어림): 입구 계단만 높아요
    [1029991] = {
        { 368, 376, 184, 192, 0.58, 0.00, x = 1 }, { 368, 376, 192, 200, 0.00, 0.03, x = 1 }, { 376, 384, 328, 336, 0.33, 0.00, x = 1 }, { 376, 384, 448, 456, 0.35, 0.00, x = 1 }, { 384, 392, 184, 192, 0.00, 0.17, x = 1 },
        { 384, 392, 192, 200, 0.90, 0.00, x = 1 }, { 384, 392, 328, 336, 0.00, 0.04, x = 1 }, { 384, 392, 336, 344, 1.00, 0.00, x = 1 }, { 384, 392, 448, 456, 0.00, 0.18, x = 1 }, { 400, 408, 200, 208, 0.00, 0.66, x = 1 },
        { 416, 424, 376, 384, 0.95, 0.00, x = 1 }, { 416, 424, 384, 392, 0.95, 0.00, x = 1 }, { 416, 424, 392, 400, 0.95, 0.00, x = 1 }, { 416, 424, 400, 408, 0.95, 0.00, x = 1 }, { 424, 432, 392, 400, 0.00, 0.95, x = 1 },
        { 576, 584, 472, 480, 0.08, 0.00, x = 1 }, { 616, 624, 168, 176, 0.42, 0.36, x = 1 }, { 624, 632, 168, 176, 0.35, 0.23, x = 1 }, { 632, 640, 160, 168, 0.00, 0.09, x = 1 }, { 632, 640, 168, 176, 0.21, 0.09, x = 1 },
        { 640, 648, 152, 160, 0.04, 0.00, x = 1 }, { 640, 648, 160, 168, 0.07, 0.00, x = 1 }, { 640, 648, 168, 176, 0.07, 0.00, x = 1 }, { 696, 704, 184, 192, 0.07, 0.01, x = 1 }, { 696, 704, 328, 336, 0.01, 0.09, x = 1 },
        slope = true, up = { { 644.6, 171.0, 621.3, 171.0 } },
    },
    -- 영주의전당 (2026-12-31 · 높이는 어림): 옆 복도 · 동굴 높이는 짐작
    [1030651] = {
        { 432, 440, 416, 424, 0.30, 0.30, x = 1 }, { 432, 440, 424, 432, 0.30, 0.30, x = 1 }, { 432, 440, 432, 440, 0.30, 0.30, x = 1 }, { 432, 440, 440, 448, 0.30, 0.30, x = 1 }, { 432, 440, 448, 456, 0.30, 0.30, x = 1 },
        { 432, 440, 456, 464, 0.30, 0.30, x = 1 }, { 432, 440, 464, 472, 0.30, 0.30, x = 1 }, { 432, 440, 472, 480, 0.30, 0.30, x = 1 }, { 432, 440, 480, 488, 0.30, 0.30, x = 1 }, { 432, 440, 488, 496, 0.30, 0.30, x = 1 },
        { 432, 440, 496, 504, 0.30, 0.30, x = 1 }, { 432, 440, 504, 512, 0.30, 0.30, x = 1 }, { 432, 440, 512, 520, 0.30, 0.30, x = 1 }, { 440, 448, 416, 424, 0.30, 0.30, x = 1 }, { 440, 448, 512, 520, 0.30, 0.30, x = 1 },
        { 440, 448, 520, 528, 0.30, 0.30, x = 1 }, { 448, 456, 416, 424, 0.30, 0.20, x = 1 }, { 448, 456, 520, 528, 0.30, 0.30, x = 1 }, { 456, 464, 416, 424, 0.20, 0.10, x = 1 }, { 456, 464, 520, 528, 0.30, 0.30, x = 1 },
        { 464, 472, 416, 424, 0.06, 0.00, x = 1 }, { 464, 472, 520, 528, 0.30, 0.30, x = 1 }, { 472, 480, 416, 424, 0.24, 0.06, x = 1 }, { 472, 480, 520, 528, 0.30, 0.25, x = 1 }, { 480, 488, 520, 528, 0.24, 0.10, x = 1 },
        { 488, 496, 520, 528, 0.10, 0.00, x = 1 }, { 496, 504, 536, 544, 0.00, 0.04, x = 1 }, { 496, 504, 544, 552, 0.00, 0.04, x = 1 }, { 496, 504, 552, 560, 0.00, 0.04, x = 1 }, { 496, 504, 560, 568, 0.00, 0.04, x = 1 },
        { 504, 512, 120, 128, 0.00, 0.08, x = 1 }, { 504, 512, 336, 344, 0.99, 0.00, x = 1 }, { 504, 512, 560, 568, 0.18, 0.18, x = 1 }, { 512, 520, 128, 136, 0.08, 0.08, x = 1 }, { 512, 520, 136, 144, 0.08, 0.08, x = 1 },
        { 512, 520, 576, 584, 0.06, 0.06, x = 1 }, { 512, 520, 584, 592, 0.20, 0.20, x = 1 }, { 512, 520, 592, 600, 0.33, 0.33, x = 1 }, { 512, 520, 600, 608, 0.46, 0.46, x = 1 }, { 512, 520, 608, 616, 0.55, 0.55, x = 1 },
        { 512, 520, 616, 624, 0.55, 0.55, x = 1 }, { 560, 568, 344, 352, 0.00, -0.06, x = 1 }, { 560, 568, 416, 424, 0.00, 0.06, x = 1 }, { 568, 576, 344, 352, -0.07, -0.12, x = 1 }, { 568, 576, 416, 424, 0.10, 0.19, x = 1 },
        { 576, 584, 344, 352, -0.12, -0.17, x = 1 }, { 576, 584, 416, 424, 0.20, 0.30, x = 1 }, { 584, 592, 344, 352, -0.18, -0.23, x = 1 }, { 584, 592, 416, 424, 0.30, 0.30, x = 1 }, { 592, 600, 336, 344, -0.24, -0.29, x = 1 },
        { 592, 600, 344, 352, -0.24, -0.29, x = 1 }, { 592, 600, 416, 424, 0.30, 0.30, x = 1 }, { 592, 600, 424, 432, 0.30, 0.30, x = 1 }, { 592, 600, 432, 440, 0.30, 0.30, x = 1 }, { 592, 600, 440, 448, 0.30, 0.30, x = 1 },
        { 592, 600, 448, 456, 0.30, 0.30, x = 1 }, { 600, 608, 336, 344, -0.29, -0.35, x = 1 }, { 600, 608, 448, 456, 0.30, 0.30, x = 1 }, { 608, 616, 336, 344, -0.35, -0.40, x = 1 }, { 608, 616, 448, 456, 0.30, 0.30, x = 1 },
        { 616, 624, 336, 344, -0.40, -0.40, x = 1 }, { 616, 624, 448, 456, 0.30, 0.30, x = 1 }, { 624, 632, 336, 344, -0.40, -0.40, x = 1 }, { 624, 632, 448, 456, 0.30, 0.30, x = 1 }, { 632, 640, 336, 344, -0.40, -0.40, x = 1 },
        { 632, 640, 448, 456, 0.30, 0.30, x = 1 }, { 640, 648, 336, 344, -0.40, -0.40, x = 1 }, { 640, 648, 448, 456, 0.30, 0.30, x = 1 }, { 648, 656, 336, 344, -0.40, -0.40, x = 1 }, { 648, 656, 448, 456, 0.30, 0.30, x = 1 },
        { 656, 664, 328, 336, -0.40, -0.40, x = 1 }, { 656, 664, 336, 344, -0.40, -0.40, x = 1 }, { 656, 664, 440, 448, 0.30, 0.30, x = 1 }, { 656, 664, 448, 456, 0.30, 0.30, x = 1 }, { 664, 672, 328, 336, -0.40, -0.40, x = 1 },
        { 664, 672, 440, 448, 0.30, 0.30, x = 1 }, { 672, 680, 328, 336, -0.40, -0.40, x = 1 }, { 672, 680, 432, 440, 0.30, 0.30, x = 1 }, { 672, 680, 440, 448, 0.30, 0.30, x = 1 }, { 680, 688, 320, 328, -0.40, -0.40, x = 1 },
        { 680, 688, 328, 336, -0.40, -0.40, x = 1 }, { 680, 688, 432, 440, 0.30, 0.30, x = 1 }, { 688, 696, 320, 328, -0.40, -0.40, x = 1 }, { 688, 696, 384, 392, -0.15, -0.15, x = 1 }, { 688, 696, 392, 400, -0.02, -0.02, x = 1 },
        { 688, 696, 400, 408, 0.12, 0.12, x = 1 }, { 688, 696, 408, 416, 0.26, 0.26, x = 1 }, { 688, 696, 416, 424, 0.30, 0.30, x = 1 }, { 688, 696, 424, 432, 0.30, 0.30, x = 1 }, { 688, 696, 432, 440, 0.30, 0.30, x = 1 },
        { 696, 704, 320, 328, -0.40, -0.40, x = 1 }, { 696, 704, 352, 360, -0.40, -0.40, x = 1 }, { 696, 704, 360, 368, -0.40, -0.40, x = 1 }, { 696, 704, 368, 376, -0.40, -0.40, x = 1 }, { 696, 704, 376, 384, -0.29, -0.29, x = 1 },
        { 696, 704, 384, 392, -0.15, -0.15, x = 1 }, { 704, 712, 320, 328, -0.40, -0.40, x = 1 }, { 704, 712, 328, 336, -0.40, -0.40, x = 1 }, { 704, 712, 336, 344, -0.40, -0.40, x = 1 }, { 704, 712, 344, 352, -0.40, -0.40, x = 1 },
        { 704, 712, 352, 360, -0.40, -0.40, x = 1 }, { 712, 720, 312, 320, -0.40, -0.40, x = 1 }, { 712, 720, 320, 328, -0.40, -0.40, x = 1 }, { 712, 720, 328, 336, -0.40, -0.40, x = 1 }, { 720, 728, 312, 320, -0.40, -0.40, x = 1 },
        slope = true, up = { { 515.9, 575.2, 515.9, 608.9 }, { 607.6, 340.3, 564.5, 350.7 } },
    },
    -- 폐광 (2026-12-31 · 높이는 어림): 모형 높이를 길이 지나는 칸마다 옮겨 적음
    [291] = {
        { 550, 560, 580, 590, 0.03, 0.03 }, { 560, 570, 410, 420, -0.05, -0.05 }, { 560, 570, 420, 430, -0.05, -0.05 }, { 560, 570, 430, 440, -0.05, -0.05 }, { 560, 570, 580, 590, 0.14, 0.14 }, { 570, 580, 410, 420, -0.05, -0.05 },
        { 570, 580, 430, 440, -0.05, -0.05 }, { 570, 580, 440, 450, -0.05, -0.05 }, { 570, 580, 450, 460, -0.05, -0.05 }, { 570, 580, 580, 590, 0.25, 0.25 }, { 580, 590, 400, 410, -0.05, -0.05 }, { 580, 590, 450, 460, -0.05, -0.05 },
        { 580, 590, 460, 470, -0.05, -0.05 }, { 580, 590, 580, 590, 0.35, 0.35 }, { 590, 600, 390, 400, -0.05, -0.05 }, { 590, 600, 400, 410, -0.05, -0.05 }, { 590, 600, 460, 470, -0.05, -0.05 }, { 590, 600, 470, 480, -0.05, -0.03 },
        { 590, 600, 580, 590, 0.45, 0.45 }, { 590, 600, 590, 600, 0.45, 0.45 }, { 600, 610, 370, 380, 0.00, -0.05 }, { 600, 610, 390, 400, -0.05, -0.05 }, { 600, 610, 470, 480, -0.05, -0.04 }, { 600, 610, 480, 490, 0.49, 0.75 },
        { 600, 610, 590, 600, 0.56, 0.56 }, { 610, 620, 370, 380, 0.00, -0.05 }, { 610, 620, 380, 390, -0.05, -0.05 }, { 610, 620, 390, 400, -0.05, -0.05 }, { 610, 620, 480, 490, 0.73, 0.74 }, { 610, 620, 490, 500, 0.74, 0.74 },
        { 610, 620, 500, 510, 0.74, 0.75 }, { 610, 620, 510, 520, 0.75, 0.75 }, { 610, 620, 520, 530, 0.75, 0.75 }, { 610, 620, 530, 540, 0.75, 0.75 }, { 610, 620, 590, 600, 0.66, 0.66 }, { 620, 630, 540, 550, 0.75, 0.75 },
        { 620, 630, 550, 560, 0.75, 0.75 }, { 620, 630, 590, 600, 0.75, 0.75 }, { 620, 630, 600, 610, 0.75, 0.75 }, { 630, 640, 550, 560, 0.75, 0.75 }, { 630, 640, 560, 570, 0.75, 0.75 }, { 630, 640, 570, 580, 0.75, 0.75 },
        { 630, 640, 600, 610, 0.75, 0.75 }, { 640, 650, 570, 580, 0.75, 0.75 }, { 640, 650, 580, 590, 0.75, 0.75 }, { 640, 650, 590, 600, 0.75, 0.75 }, { 640, 650, 600, 610, 0.75, 0.75 }, { 650, 660, 590, 600, 0.75, 0.75 },
        { 650, 660, 600, 610, 0.75, 0.75 },
        slope = true, up = { { 567.3, 414.5, 574.5, 468.2 } },
    },
    [292] = {
        { 340, 350, 320, 330, 0.10, 0.10 }, { 350, 360, 320, 330, 0.10, 0.10 }, { 360, 370, 320, 330, 0.10, 0.10 }, { 370, 380, 320, 330, 0.10, 0.10 }, { 380, 390, 320, 330, 0.10, 0.10 }, { 390, 400, 310, 320, -0.32, 0.10 },
        { 390, 400, 320, 330, 0.10, 0.10 }, { 400, 410, 310, 320, 0.10, 0.10 }, { 410, 420, 290, 300, 0.10, 0.10 }, { 410, 420, 300, 310, 0.10, 0.10 }, { 410, 420, 310, 320, 0.10, 0.10 }, { 420, 430, 170, 180, 0.10, 0.10 },
        { 420, 430, 180, 190, 0.10, 0.10 }, { 420, 430, 190, 200, 0.10, 0.10 }, { 420, 430, 200, 210, 0.10, 0.10 }, { 420, 430, 210, 220, 0.10, 0.10 }, { 420, 430, 220, 230, 0.10, 0.10 }, { 420, 430, 230, 240, 0.10, 0.10 },
        { 420, 430, 240, 250, 0.10, 0.10 }, { 420, 430, 250, 260, 0.10, 0.10 }, { 420, 430, 260, 270, 0.10, 0.10 }, { 420, 430, 270, 280, 0.10, 0.10 }, { 420, 430, 280, 290, 0.10, 0.10 }, { 420, 430, 290, 300, 0.10, 0.10 },
        { 430, 440, 150, 160, 0.10, 0.10 }, { 430, 440, 160, 170, 0.10, 0.10 }, { 440, 450, 140, 150, 0.10, 0.10 }, { 440, 450, 150, 160, 0.10, 0.10 }, { 450, 460, 140, 150, 0.10, 0.10 }, { 460, 470, 130, 140, 0.10, 0.10 },
        { 460, 470, 140, 150, 0.10, 0.10 }, { 470, 480, 130, 140, 0.10, 0.10 }, { 480, 490, 130, 140, 0.10, 0.10 }, { 490, 500, 130, 140, 0.10, 0.10 }, { 490, 500, 140, 150, 0.10, 0.08 }, { 500, 510, 140, 150, 0.08, 0.08 },
        { 510, 520, 140, 150, 0.08, 0.08 }, { 520, 530, 150, 160, -0.35, -0.35 }, { 520, 530, 300, 310, 1.07, 1.09 }, { 520, 530, 310, 320, 1.09, 1.02 }, { 520, 530, 320, 330, 1.01, 0.98 }, { 520, 530, 330, 340, 0.97, 0.94 },
        { 530, 540, 150, 160, -0.35, -0.35 }, { 530, 540, 160, 170, -0.35, -0.35 }, { 530, 540, 220, 230, 0.62, 0.62 }, { 530, 540, 230, 240, 0.62, 0.63 }, { 530, 540, 240, 250, 0.64, 0.65 }, { 530, 540, 250, 260, 0.65, 0.66 },
        { 530, 540, 260, 270, 0.66, 0.67 }, { 530, 540, 270, 280, 0.67, 0.69 }, { 530, 540, 280, 290, 0.69, 0.71 }, { 530, 540, 290, 300, 0.71, 0.72 }, { 530, 540, 300, 310, 0.74, 1.11 }, { 530, 540, 310, 320, 1.11, 1.12 },
        { 530, 540, 340, 350, 0.93, 0.92 }, { 530, 540, 350, 360, 0.91, 0.90 }, { 540, 550, 150, 160, 0.27, 0.35 }, { 540, 550, 160, 170, 0.35, 0.15 }, { 540, 550, 200, 210, 0.61, 0.61 }, { 540, 550, 210, 220, 0.61, 1.20 },
        { 540, 550, 220, 230, 1.53, 1.53 }, { 540, 550, 230, 240, 1.53, 1.49 }, { 540, 550, 240, 250, 1.49, 1.47 }, { 540, 550, 250, 260, 1.46, 1.43 }, { 540, 550, 310, 320, 1.12, 1.14 }, { 540, 550, 320, 330, 1.14, 1.15 },
        { 540, 550, 330, 340, 1.15, 0.81 }, { 540, 550, 340, 350, 0.81, 0.83 }, { 540, 550, 350, 360, 0.83, 0.88 }, { 540, 550, 360, 370, 0.88, 0.87 }, { 550, 560, 160, 170, 0.43, 0.53 }, { 550, 560, 170, 180, 0.55, 0.61 },
        { 550, 560, 180, 190, 0.61, 0.61 }, { 550, 560, 190, 200, 0.61, 0.61 }, { 550, 560, 200, 210, 0.61, 1.60 }, { 550, 560, 210, 220, 1.61, 1.61 }, { 550, 560, 220, 230, 1.60, 1.55 }, { 550, 560, 250, 260, 1.45, 1.43 },
        { 550, 560, 260, 270, 1.42, 1.40 }, { 550, 560, 270, 280, 1.40, 1.38 }, { 550, 560, 280, 290, 1.37, 1.35 }, { 550, 560, 320, 330, 1.14, 1.17 }, { 550, 560, 330, 340, 1.18, 1.17 }, { 560, 570, 170, 180, 0.62, 0.62 },
        { 560, 570, 180, 190, 0.62, 0.60 }, { 560, 570, 210, 220, 1.62, 1.63 }, { 560, 570, 280, 290, 1.14, 1.33 }, { 560, 570, 290, 300, 1.33, 1.31 }, { 560, 570, 300, 310, 1.31, 1.28 }, { 560, 570, 310, 320, 1.28, 1.25 },
        { 560, 570, 320, 330, 1.25, 1.22 }, { 560, 570, 330, 340, 1.21, 1.19 }, { 570, 580, 170, 180, 0.62, 0.62 }, { 570, 580, 210, 220, 1.23, 1.65 }, { 570, 580, 220, 230, 1.65, 0.76 }, { 580, 590, 170, 180, 0.62, 0.62 },
        { 580, 590, 220, 230, 1.65, 1.65 }, { 580, 590, 230, 240, 1.65, 1.65 }, { 590, 600, 160, 170, 0.87, 0.62 }, { 590, 600, 170, 180, 0.62, 0.58 }, { 590, 600, 230, 240, 0.55, 1.65 }, { 590, 600, 240, 250, 1.65, 1.65 },
        { 600, 610, 160, 170, 0.62, 0.62 }, { 600, 610, 240, 250, 1.65, 1.65 }, { 600, 610, 250, 260, 1.65, 1.65 }, { 600, 610, 260, 270, 1.65, 1.65 }, { 600, 610, 270, 280, 1.65, 1.65 }, { 600, 610, 280, 290, 1.65, 1.65 },
        { 600, 610, 290, 300, 1.65, 1.65 }, { 610, 620, 160, 170, 0.62, 0.62 }, { 620, 630, 160, 170, 0.62, 0.62 }, { 620, 630, 170, 180, 0.62, 0.55 }, { 630, 640, 170, 180, 0.62, 0.59 }, { 640, 650, 170, 180, 0.62, 0.62 },
        slope = true, up = { { 539.2, 145.2, 559.2, 171.3 }, { 561.2, 307.7, 549.2, 255.5 } },
    },
    -- 발굴현장 (2026-12-31 · 높이는 어림): 입구 언덕에서 호수로 내려가요
    [1029981] = {
        { 80, 88, 248, 256, 0.40, 0.40, x = 1 }, { 80, 88, 256, 264, 0.40, 0.39, x = 1 }, { 80, 88, 264, 272, 0.38, 0.38, x = 1 }, { 80, 88, 272, 280, 0.36, 0.35, x = 1 }, { 80, 88, 280, 288, 0.33, 0.32, x = 1 },
        { 80, 88, 384, 392, 0.24, 0.24, x = 1 }, { 88, 96, 280, 288, 0.32, 0.32, x = 1 }, { 88, 96, 288, 296, 0.31, 0.30, x = 1 }, { 88, 96, 296, 304, 0.30, 0.30, x = 1 }, { 88, 96, 328, 336, 0.29, 0.29, x = 1 },
        { 88, 96, 336, 344, 0.28, 0.28, x = 1 }, { 88, 96, 344, 352, 0.27, 0.27, x = 1 }, { 88, 96, 352, 360, 0.26, 0.26, x = 1 }, { 88, 96, 360, 368, 0.25, 0.25, x = 1 }, { 88, 96, 368, 376, 0.25, 0.25, x = 1 },
        { 88, 96, 376, 384, 0.25, 0.25, x = 1 }, { 88, 96, 384, 392, 0.24, 0.24, x = 1 }, { 88, 96, 392, 400, 0.23, 0.22, x = 1 }, { 88, 96, 400, 408, 0.21, 0.21, x = 1 }, { 88, 96, 408, 416, 0.20, 0.20, x = 1 },
        { 96, 104, 296, 304, 0.30, 0.30, x = 1 }, { 96, 104, 304, 312, 0.30, 0.30, x = 1 }, { 96, 104, 312, 320, 0.30, 0.30, x = 1 }, { 96, 104, 320, 328, 0.30, 0.30, x = 1 }, { 96, 104, 328, 336, 0.29, 0.29, x = 1 },
        { 96, 104, 408, 416, 0.20, 0.20, x = 1 }, { 96, 104, 416, 424, 0.20, 0.20, x = 1 }, { 104, 112, 312, 320, 0.30, 0.30, x = 1 }, { 104, 112, 416, 424, 0.20, 0.20, x = 1 }, { 104, 112, 424, 432, 0.20, 0.20, x = 1 },
        { 112, 120, 304, 312, 0.30, 0.30, x = 1 }, { 112, 120, 312, 320, 0.30, 0.30, x = 1 }, { 112, 120, 424, 432, 0.20, 0.20, x = 1 }, { 112, 120, 432, 440, 0.20, 0.20, x = 1 }, { 120, 128, 304, 312, 0.30, 0.30, x = 1 },
        { 120, 128, 432, 440, 0.20, 0.19, x = 1 }, { 128, 136, 304, 312, 0.30, 0.30, x = 1 }, { 128, 136, 440, 448, 0.18, 0.17, x = 1 }, { 128, 136, 448, 456, 0.17, 0.16, x = 1 }, { 136, 144, 304, 312, 0.30, 0.30, x = 1 },
        { 136, 144, 448, 456, 0.16, 0.16, x = 1 }, { 144, 152, 304, 312, 0.30, 0.30, x = 1 }, { 144, 152, 456, 464, 0.15, 0.15, x = 1 }, { 144, 152, 464, 472, 0.15, 0.15, x = 1 }, { 152, 160, 304, 312, 0.30, 0.30, x = 1 },
        { 152, 160, 464, 472, 0.15, 0.15, x = 1 }, { 160, 168, 304, 312, 0.30, 0.30, x = 1 }, { 160, 168, 464, 472, 0.15, 0.15, x = 1 }, { 160, 168, 472, 480, 0.15, 0.15, x = 1 }, { 168, 176, 304, 312, 0.30, 0.29, x = 1 },
        { 168, 176, 472, 480, 0.15, 0.15, x = 1 }, { 176, 184, 304, 312, 0.29, 0.28, x = 1 }, { 176, 184, 312, 320, 0.29, 0.28, x = 1 }, { 176, 184, 472, 480, 0.15, 0.15, x = 1 }, { 184, 192, 312, 320, 0.27, 0.26, x = 1 },
        { 184, 192, 464, 472, 0.15, 0.15, x = 1 }, { 184, 192, 472, 480, 0.15, 0.15, x = 1 }, { 192, 200, 312, 320, 0.26, 0.26, x = 1 }, { 192, 200, 464, 472, 0.15, 0.15, x = 1 }, { 200, 208, 312, 320, 0.26, 0.25, x = 1 },
        { 200, 208, 320, 328, 0.25, 0.25, x = 1 }, { 200, 208, 464, 472, 0.15, 0.15, x = 1 }, { 208, 216, 320, 328, 0.25, 0.25, x = 1 }, { 208, 216, 464, 472, 0.15, 0.15, x = 1 }, { 216, 224, 320, 328, 0.25, 0.25, x = 1 },
        { 216, 224, 456, 464, 0.15, 0.15, x = 1 }, { 216, 224, 464, 472, 0.15, 0.15, x = 1 }, { 224, 232, 312, 320, 0.25, 0.25, x = 1 }, { 224, 232, 320, 328, 0.25, 0.25, x = 1 }, { 224, 232, 456, 464, 0.15, 0.15, x = 1 },
        { 232, 240, 288, 296, 0.25, 0.25, x = 1 }, { 232, 240, 296, 304, 0.25, 0.25, x = 1 }, { 232, 240, 304, 312, 0.25, 0.25, x = 1 }, { 232, 240, 312, 320, 0.25, 0.25, x = 1 }, { 232, 240, 456, 464, 0.15, 0.15, x = 1 },
        { 240, 248, 256, 264, 0.25, 0.25, x = 1 }, { 240, 248, 264, 272, 0.25, 0.25, x = 1 }, { 240, 248, 272, 280, 0.25, 0.25, x = 1 }, { 240, 248, 280, 288, 0.25, 0.25, x = 1 }, { 240, 248, 288, 296, 0.25, 0.24, x = 1 },
        { 240, 248, 456, 464, 0.15, 0.15, x = 1 }, { 248, 256, 256, 264, 0.25, 0.25, x = 1 }, { 248, 256, 456, 464, 0.15, 0.14, x = 1 }, { 248, 256, 464, 472, 0.15, 0.14, x = 1 }, { 256, 264, 256, 264, 0.25, 0.25, x = 1 },
        { 256, 264, 464, 472, 0.14, 0.13, x = 1 }, { 264, 272, 256, 264, 0.25, 0.25, x = 1 }, { 264, 272, 264, 272, 0.25, 0.25, x = 1 }, { 264, 272, 272, 280, 0.25, 0.24, x = 1 }, { 264, 272, 464, 472, 0.13, 0.11, x = 1 },
        { 272, 280, 272, 280, 0.24, 0.24, x = 1 }, { 272, 280, 280, 288, 0.24, 0.23, x = 1 }, { 272, 280, 288, 296, 0.23, 0.22, x = 1 }, { 272, 280, 464, 472, 0.11, 0.11, x = 1 }, { 280, 288, 296, 304, 0.22, 0.21, x = 1 },
        { 280, 288, 304, 312, 0.21, 0.21, x = 1 }, { 280, 288, 312, 320, 0.21, 0.20, x = 1 }, { 280, 288, 464, 472, 0.10, 0.10, x = 1 }, { 288, 296, 320, 328, 0.20, 0.20, x = 1 }, { 288, 296, 328, 336, 0.20, 0.20, x = 1 },
        { 288, 296, 336, 344, 0.20, 0.20, x = 1 }, { 288, 296, 456, 464, 0.10, 0.10, x = 1 }, { 288, 296, 464, 472, 0.10, 0.10, x = 1 }, { 296, 304, 336, 344, 0.20, 0.19, x = 1 }, { 296, 304, 456, 464, 0.10, 0.10, x = 1 },
        { 304, 312, 328, 336, 0.20, 0.20, x = 1 }, { 304, 312, 336, 344, 0.19, 0.19, x = 1 }, { 304, 312, 448, 456, 0.10, 0.09, x = 1 }, { 312, 320, 312, 320, 0.20, 0.20, x = 1 }, { 312, 320, 320, 328, 0.20, 0.20, x = 1 },
        { 312, 320, 328, 336, 0.20, 0.20, x = 1 }, { 312, 320, 440, 448, 0.08, 0.07, x = 1 }, { 312, 320, 448, 456, 0.09, 0.07, x = 1 }, { 320, 328, 312, 320, 0.20, 0.20, x = 1 }, { 320, 328, 440, 448, 0.06, 0.06, x = 1 },
        { 328, 336, 312, 320, 0.20, 0.19, x = 1 }, { 328, 336, 440, 448, 0.06, 0.05, x = 1 }, { 336, 344, 312, 320, 0.19, 0.18, x = 1 }, { 336, 344, 440, 448, 0.05, 0.05, x = 1 }, { 344, 352, 312, 320, 0.17, 0.16, x = 1 },
        { 352, 360, 312, 320, 0.16, 0.15, x = 1 }, { 360, 368, 312, 320, 0.15, 0.15, x = 1 }, { 368, 376, 312, 320, 0.15, 0.15, x = 1 }, { 376, 384, 312, 320, 0.15, 0.14, x = 1 }, { 384, 392, 312, 320, 0.14, 0.12, x = 1 },
        { 392, 400, 312, 320, 0.12, 0.09, x = 1 }, { 400, 408, 304, 312, 0.08, 0.06, x = 1 }, { 400, 408, 312, 320, 0.08, 0.06, x = 1 }, { 408, 416, 304, 312, 0.06, 0.05, x = 1 }, { 416, 424, 304, 312, 0.05, 0.05, x = 1 },
        { 424, 432, 296, 304, 0.05, 0.04, x = 1 }, { 424, 432, 304, 312, 0.05, 0.04, x = 1 }, { 432, 440, 296, 304, 0.04, 0.03, x = 1 }, { 440, 448, 288, 296, 0.03, -0.16, x = 1 }, { 448, 456, 288, 296, -0.17, -0.19, x = 1 },
        { 456, 464, 280, 288, -0.19, -0.05, x = 1 }, { 456, 464, 288, 296, -0.19, -0.05, x = 1 }, { 464, 472, 280, 288, -0.01, 0.03, x = 1 }, { 472, 480, 272, 280, 0.02, 0.02, x = 1 }, { 472, 480, 280, 288, 0.03, 0.03, x = 1 },
        { 480, 488, 272, 280, 0.02, 0.02, x = 1 }, { 488, 496, 264, 272, 0.02, 0.02, x = 1 }, { 488, 496, 272, 280, 0.02, 0.02, x = 1 }, { 496, 504, 264, 272, 0.02, 0.01, x = 1 }, { 568, 576, 216, 224, 0.02, 0.02, x = 1 },
        { 568, 576, 224, 232, 0.02, 0.02, x = 1 }, { 576, 584, 208, 216, 0.02, 0.03, x = 1 }, { 576, 584, 216, 224, 0.02, 0.03, x = 1 }, { 584, 592, 200, 208, 0.03, 0.04, x = 1 }, { 584, 592, 208, 216, 0.03, 0.04, x = 1 },
        { 592, 600, 200, 208, 0.04, 0.04, x = 1 }, { 600, 608, 192, 200, 0.03, 0.03, x = 1 }, { 608, 616, 192, 200, 0.03, 0.03, x = 1 }, { 616, 624, 184, 192, 0.02, -0.02, x = 1 }, { 616, 624, 192, 200, 0.03, 0.03, x = 1 },
        { 624, 632, 184, 192, -0.04, -0.18, x = 1 }, { 632, 640, 184, 192, -0.17, -0.01, x = 1 }, { 648, 656, 168, 176, 0.03, 0.07, x = 1 }, { 648, 656, 176, 184, 0.02, 0.04, x = 1 }, { 656, 664, 168, 176, 0.07, 0.13, x = 1 },
        { 664, 672, 160, 168, 0.17, 0.20, x = 1 }, { 672, 680, 152, 160, 0.21, 0.23, x = 1 }, { 672, 680, 160, 168, 0.20, 0.22, x = 1 }, { 680, 688, 144, 152, 0.27, 0.35, x = 1 }, { 680, 688, 152, 160, 0.24, 0.30, x = 1 },
        { 688, 696, 144, 152, 0.36, 0.44, x = 1 }, { 696, 704, 144, 152, 0.45, 0.49, x = 1 }, { 704, 712, 136, 144, 0.50, 0.52, x = 1 }, { 712, 720, 136, 144, 0.53, 0.59, x = 1 }, { 720, 728, 128, 136, 0.65, 0.74, x = 1 },
        { 728, 736, 128, 136, 0.74, 0.78, x = 1 }, { 736, 744, 128, 136, 0.78, 0.79, x = 1 }, { 744, 752, 128, 136, 0.79, 0.80, x = 1 }, { 752, 760, 128, 136, 0.80, 0.82, x = 1 }, { 760, 768, 128, 136, 0.83, 0.88, x = 1 },
        { 768, 776, 128, 136, 0.89, 0.92, x = 1 }, { 776, 784, 128, 136, 0.92, 0.94, x = 1 }, { 776, 784, 136, 144, 0.93, 0.94, x = 1 }, { 784, 792, 136, 144, 0.94, 0.95, x = 1 }, { 784, 792, 144, 152, 0.94, 0.94, x = 1 },
        { 792, 800, 144, 152, 0.94, 0.95, x = 1 }, { 792, 800, 152, 160, 0.94, 0.94, x = 1 }, { 800, 808, 152, 160, 0.94, 0.96, x = 1 }, { 808, 816, 152, 160, 0.96, 0.97, x = 1 }, { 816, 824, 152, 160, 0.98, 0.99, x = 1 },
        { 824, 832, 152, 160, 0.99, 1.00, x = 1 }, { 832, 840, 152, 160, 1.00, 1.00, x = 1 }, { 840, 848, 152, 160, 1.00, 1.00, x = 1 }, { 848, 856, 152, 160, 1.00, 0.99, x = 1 }, { 856, 864, 152, 160, 0.99, 0.99, x = 1 },
        { 864, 872, 152, 160, 0.99, 0.99, x = 1 }, { 872, 880, 152, 160, 0.99, 0.99, x = 1 }, { 880, 888, 152, 160, 0.99, 1.00, x = 1 }, { 888, 896, 152, 160, 1.00, 1.00, x = 1 }, { 896, 904, 152, 160, 1.00, 1.00, x = 1 },
        { 896, 904, 160, 168, 1.00, 1.00, x = 1 }, { 896, 904, 168, 176, 1.00, 1.00, x = 1 },
        slope = true, up = { { 661.4, 171.3, 694.4, 147.2 } },
    },
    -- 놈리건 (2026-12-31 · 높이는 어림): 모형 높이를 길이 지나는 칸마다 옮겨 적음
    [226] = {
        { 560, 570, 330, 340, -0.55, -0.55 }, { 570, 580, 410, 420, -0.05, -0.09 }, { 580, 590, 420, 430, -0.12, -0.11 }, { 580, 590, 430, 440, -0.04, -0.00 }, { 590, 600, 430, 440, -0.10, -0.11 }, { 590, 600, 440, 450, -0.07, -0.00 },
        { 600, 610, 440, 450, -0.12, -0.09 }, { 600, 610, 450, 460, -0.03, -0.00 }, { 620, 630, 210, 220, -0.04, -0.00 }, { 620, 630, 220, 230, -0.01, -0.05 }, { 620, 630, 230, 240, -0.07, -0.00 }, { 630, 640, 460, 470, -0.07, -0.00 },
        slope = true, up = {  },
    },
    [227] = {
        { 160, 170, 430, 440, -0.06, -0.07 }, { 170, 180, 440, 450, -0.12, -0.07 }, { 180, 190, 440, 450, -0.12, -0.12 }, { 190, 200, 440, 450, -0.12, -0.12 }, { 200, 210, 440, 450, -0.11, -0.12 }, { 430, 440, 450, 460, -0.03, -0.01 },
        { 450, 460, 450, 460, -0.10, 0.00 }, { 460, 470, 450, 460, -0.12, -0.00 }, { 470, 480, 450, 460, -0.12, -0.00 }, { 480, 490, 450, 460, -0.11, -0.00 }, { 520, 530, 430, 440, -0.10, -0.03 }, { 520, 530, 440, 450, -0.09, -0.00 },
        { 530, 540, 380, 390, -0.05, -0.04 }, { 530, 540, 410, 420, -0.06, -0.07 }, { 530, 540, 420, 430, -0.06, -0.01 }, { 540, 550, 340, 350, -0.07, -0.00 }, { 540, 550, 370, 380, -0.05, -0.07 }, { 540, 550, 380, 390, -0.07, -0.00 },
        { 660, 670, 310, 320, -0.12, -0.00 }, { 670, 680, 300, 310, -0.12, -0.12 }, { 680, 690, 300, 310, -0.15, -0.15 }, { 690, 700, 300, 310, -0.32, -0.32 }, { 700, 710, 300, 310, -0.40, -0.40 }, { 710, 720, 300, 310, -0.40, -0.40 },
        { 720, 730, 300, 310, -0.40, -0.40 }, { 730, 740, 290, 300, -0.40, -0.40 }, { 740, 750, 290, 300, -0.40, -0.40 }, { 740, 750, 300, 310, -0.40, -0.40 }, { 750, 760, 300, 310, -0.40, -0.40 }, { 760, 770, 290, 300, -0.40, -0.40 },
        { 760, 770, 300, 310, -0.40, -0.40 }, { 770, 780, 290, 300, -0.40, -0.40 }, { 780, 790, 280, 290, -0.40, -0.40 }, { 780, 790, 290, 300, -0.40, -0.40 }, { 790, 800, 280, 290, -0.40, -0.40 }, { 800, 810, 280, 290, -0.40, -0.40 },
        { 810, 820, 290, 300, -0.40, -0.40 }, { 820, 830, 290, 300, -0.40, -0.40 }, { 830, 840, 290, 300, -0.40, -0.40 }, { 830, 840, 300, 310, -0.40, -0.40 }, { 840, 850, 300, 310, -0.12, -0.12 }, { 840, 850, 520, 530, -0.05, -0.10 },
        slope = true, up = {  },
    },
    [228] = {
        { 250, 260, 290, 300, 0.00, -0.03 }, { 260, 270, 200, 210, -0.12, -0.24 }, { 260, 270, 210, 220, -0.24, -0.24 }, { 260, 270, 220, 230, -0.24, -0.24 }, { 260, 270, 230, 240, -0.24, -0.24 }, { 260, 270, 240, 250, -0.24, -0.12 },
        { 260, 270, 250, 260, -0.12, -0.00 }, { 270, 280, 180, 190, -0.12, -0.12 }, { 270, 280, 190, 200, -0.12, -0.12 }, { 270, 280, 200, 210, -0.12, -0.23 }, { 310, 320, 210, 220, -0.16, -0.12 }, { 310, 320, 220, 230, -0.12, -0.12 },
        { 310, 320, 230, 240, -0.12, -0.12 }, { 320, 330, 250, 260, -0.04, -0.00 }, { 320, 330, 260, 270, -0.03, 0.16 }, { 330, 340, 260, 270, 0.16, 0.24 }, { 330, 340, 270, 280, 0.25, 0.29 }, { 340, 350, 280, 290, 0.33, 0.37 },
        { 340, 350, 290, 300, 0.38, 0.42 }, { 340, 350, 360, 370, 0.74, 0.75 }, { 340, 350, 370, 380, 0.75, 0.75 }, { 340, 350, 380, 390, 0.75, 0.75 }, { 350, 360, 290, 300, 0.40, 0.45 }, { 350, 360, 300, 310, 0.46, 0.50 },
        { 350, 360, 350, 360, 0.71, 0.75 }, { 350, 360, 360, 370, 0.75, 0.75 }, { 350, 360, 390, 400, 0.75, 0.75 }, { 350, 360, 400, 410, 0.75, 0.75 }, { 350, 360, 540, 550, 0.75, 0.75 }, { 350, 360, 550, 560, 0.75, 0.75 },
        { 350, 360, 560, 570, 0.75, 0.75 }, { 360, 370, 310, 320, 0.53, 0.57 }, { 360, 370, 320, 330, 0.59, 0.63 }, { 360, 370, 330, 340, 0.64, 0.68 }, { 360, 370, 340, 350, 0.69, 0.73 }, { 360, 370, 400, 410, 0.75, 0.75 },
        { 360, 370, 410, 420, 0.75, 0.75 }, { 360, 370, 460, 470, 0.75, 0.75 }, { 360, 370, 470, 480, 0.75, 0.75 }, { 360, 370, 480, 490, 0.75, 0.75 }, { 360, 370, 490, 500, 0.75, 0.75 }, { 360, 370, 500, 510, 0.75, 0.75 },
        { 360, 370, 510, 520, 0.75, 0.75 }, { 360, 370, 530, 540, 0.75, 0.75 }, { 360, 370, 560, 570, 0.75, 0.75 }, { 360, 370, 570, 580, 0.75, 0.75 }, { 370, 380, 410, 420, 0.75, 0.75 }, { 370, 380, 420, 430, 0.75, 0.75 },
        { 370, 380, 430, 440, 0.75, 0.75 }, { 370, 380, 440, 450, 0.75, 0.75 }, { 370, 380, 450, 460, 0.75, 0.75 }, { 370, 380, 580, 590, 0.75, 0.75 }, { 380, 390, 580, 590, 0.75, 0.75 }, { 390, 400, 580, 590, 0.75, 0.75 },
        { 400, 410, 580, 590, 0.75, 0.75 }, { 410, 420, 580, 590, 0.72, 0.75 }, { 420, 430, 580, 590, 0.75, 0.75 }, { 430, 440, 580, 590, 0.75, 0.75 }, { 440, 450, 580, 590, 0.75, 0.75 }, { 440, 450, 590, 600, 0.75, 0.75 },
        { 450, 460, 590, 600, 0.75, 0.75 }, { 460, 470, 590, 600, 0.75, 0.75 }, { 470, 480, 590, 600, 0.75, 0.75 }, { 480, 490, 590, 600, 0.75, 0.75 }, { 490, 500, 470, 480, 0.61, -0.50 }, { 490, 500, 590, 600, 0.75, 0.75 },
        { 500, 510, 460, 470, 0.75, 0.75 }, { 500, 510, 470, 480, 0.75, 0.75 }, { 500, 510, 580, 590, 0.75, 0.75 }, { 500, 510, 590, 600, 0.75, 0.75 }, { 510, 520, 450, 460, 0.75, 0.75 }, { 510, 520, 460, 470, 0.75, 0.75 },
        { 510, 520, 510, 520, 0.75, 0.75 }, { 510, 520, 520, 530, 0.75, 0.75 }, { 510, 520, 530, 540, 0.75, 0.75 }, { 510, 520, 540, 550, 0.75, 0.75 }, { 510, 520, 550, 560, 0.75, 0.75 }, { 510, 520, 560, 570, 0.75, 0.75 },
        { 510, 520, 570, 580, 0.75, 0.75 }, { 510, 520, 580, 590, 0.75, 0.75 }, { 520, 530, 450, 460, 0.75, 0.75 }, { 520, 530, 460, 470, 0.75, 0.75 }, { 520, 530, 470, 480, 0.75, 0.75 }, { 520, 530, 480, 490, 0.75, 0.75 },
        { 520, 530, 490, 500, 0.75, 0.75 }, { 520, 530, 500, 510, 0.75, 0.75 }, { 520, 530, 510, 520, 0.75, 0.75 }, { 530, 540, 430, 440, 0.75, 0.75 }, { 530, 540, 440, 450, 0.75, 0.75 }, { 530, 540, 450, 460, 0.75, 0.75 },
        { 540, 550, 430, 440, 0.75, 0.75 }, { 550, 560, 420, 430, 0.75, 0.75 }, { 560, 570, 410, 420, 0.75, 0.75 }, { 560, 570, 420, 430, 0.75, 0.75 }, { 570, 580, 400, 410, 0.75, 0.75 }, { 570, 580, 410, 420, 0.75, 0.75 },
        { 580, 590, 400, 410, 0.75, 0.75 }, { 580, 590, 410, 420, 0.75, 0.75 }, { 590, 600, 410, 420, 0.75, 0.75 }, { 600, 610, 420, 430, 0.75, 0.75 }, { 600, 610, 430, 440, 0.75, 0.75 }, { 610, 620, 440, 450, 0.75, 0.75 },
        { 620, 630, 450, 460, 0.75, 0.75 }, { 620, 630, 460, 470, 0.75, 0.75 }, { 630, 640, 460, 470, 0.75, 0.75 }, { 630, 640, 470, 480, 0.75, 0.75 }, { 640, 650, 470, 480, 0.75, 0.75 }, { 640, 650, 480, 490, 0.75, 0.75 },
        { 650, 660, 480, 490, 0.75, 0.75 }, { 660, 670, 480, 490, 0.75, 0.75 }, { 660, 670, 490, 500, 0.75, 0.75 }, { 670, 680, 490, 500, 0.75, 0.75 }, { 680, 690, 490, 500, 0.75, 0.75 }, { 690, 700, 490, 500, 0.75, 0.75 },
        { 700, 710, 490, 500, 0.75, 0.75 }, { 710, 720, 490, 500, 0.75, 0.75 }, { 720, 730, 480, 490, 0.75, 0.75 }, { 720, 730, 490, 500, 0.75, 0.75 }, { 730, 740, 470, 480, 0.75, 0.75 }, { 730, 740, 480, 490, 0.75, 0.75 },
        { 740, 750, 440, 450, 0.75, 0.75 }, { 740, 750, 450, 460, 0.75, 0.75 }, { 740, 750, 460, 470, 0.75, 0.75 }, { 740, 750, 470, 480, 0.75, 0.75 }, { 750, 760, 430, 440, 0.75, 0.75 }, { 750, 760, 440, 450, 0.75, 0.75 },
        { 760, 770, 430, 440, 0.75, 0.75 }, { 770, 780, 430, 440, 0.75, 0.75 }, { 780, 790, 430, 440, 0.75, 0.75 }, { 790, 800, 430, 440, 0.75, 0.75 }, { 800, 810, 430, 440, 0.75, 0.75 }, { 810, 820, 430, 440, 0.75, 0.75 },
        { 820, 830, 420, 430, 0.75, 0.75 }, { 820, 830, 430, 440, 0.75, 0.75 }, { 830, 840, 420, 430, 0.75, 0.75 }, { 840, 850, 410, 420, 0.75, 0.75 }, { 840, 850, 420, 430, 0.75, 0.75 }, { 850, 860, 320, 330, 0.75, 0.75 },
        { 850, 860, 330, 340, 0.75, 0.75 }, { 850, 860, 340, 350, 0.75, 0.75 }, { 850, 860, 350, 360, 0.75, 0.75 }, { 850, 860, 360, 370, 0.75, 0.75 }, { 850, 860, 370, 380, 0.75, 0.75 }, { 850, 860, 380, 390, 0.75, 0.75 },
        { 850, 860, 390, 400, 0.75, 0.75 }, { 850, 860, 400, 410, 0.75, 0.75 }, { 850, 860, 410, 420, 0.75, 0.75 }, { 860, 870, 320, 330, 0.75, 0.75 },
        slope = true, up = { { 334.0, 270.1, 361.7, 308.1 } },
    },
    [229] = {
        { 270, 280, 350, 360, -0.01, -0.12 }, { 270, 280, 360, 370, -0.12, -0.12 }, { 270, 280, 370, 380, -0.12, -0.12 }, { 270, 280, 380, 390, -0.12, -0.02 }, { 270, 280, 390, 400, -0.03, -0.12 }, { 270, 280, 400, 410, -0.12, -0.12 },
        { 270, 280, 410, 420, -0.12, -0.08 }, { 280, 290, 330, 340, -0.00, -0.12 }, { 280, 290, 340, 350, -0.12, -0.06 }, { 280, 290, 350, 360, -0.03, -0.12 }, { 280, 290, 410, 420, -0.00, -0.12 }, { 280, 290, 420, 430, -0.11, -0.11 },
        { 290, 300, 420, 430, -0.03, -0.11 }, { 300, 310, 210, 220, 0.12, 0.00 }, { 300, 310, 420, 430, -0.01, -0.12 }, { 300, 310, 430, 440, -0.12, -0.12 }, { 310, 320, 190, 200, 0.11, 0.12 }, { 310, 320, 200, 210, 0.12, 0.12 },
        { 310, 320, 210, 220, 0.12, 0.03 }, { 310, 320, 430, 440, -0.12, -0.12 }, { 320, 330, 430, 440, -0.10, -0.12 }, { 330, 340, 440, 450, -0.02, -0.06 }, { 340, 350, 440, 450, -0.12, -0.12 }, { 350, 360, 440, 450, -0.12, -0.12 },
        { 360, 370, 440, 450, -0.12, -0.08 }, { 370, 380, 450, 460, -0.12, -0.09 }, { 380, 390, 450, 460, -0.12, -0.11 }, { 390, 400, 450, 460, -0.12, -0.12 }, { 400, 410, 450, 460, -0.07, -0.02 }, { 400, 410, 460, 470, -0.04, -0.05 },
        { 410, 420, 450, 460, -0.03, -0.12 }, { 410, 420, 460, 470, -0.12, -0.03 }, { 420, 430, 450, 460, -0.12, -0.12 }, { 420, 430, 460, 470, -0.12, -0.01 }, { 430, 440, 450, 460, -0.02, -0.04 }, { 440, 450, 450, 460, -0.10, -0.00 },
        { 450, 460, 440, 450, -0.03, -0.00 }, { 700, 710, 500, 510, -0.00, -0.10 }, { 710, 720, 500, 510, -0.02, -0.12 }, { 710, 720, 510, 520, -0.12, -0.12 }, { 720, 730, 500, 510, -0.00, -0.08 }, { 720, 730, 510, 520, -0.09, -0.12 },
        slope = true, up = {  },
    },
    -- 달라란 (2026-12-31 · 높이는 어림): 모형 높이를 길이 지나는 칸마다 옮겨 적음
    [1029591] = {
        { 504, 516, 144, 156, 2.88, 2.69 }, { 504, 516, 156, 168, 2.63, 1.80 }, { 504, 516, 180, 192, 0.95, 0.95 }, { 504, 516, 192, 204, 0.95, 0.42 }, { 504, 516, 204, 216, 0.42, 0.42 }, { 504, 516, 216, 228, 0.42, 0.42 },
        { 504, 516, 228, 240, 0.42, 0.25 }, { 504, 516, 240, 252, 0.09, 0.00 }, { 516, 528, 156, 168, 2.77, 0.97 }, { 516, 528, 168, 180, 0.96, 0.95 }, { 516, 528, 456, 468, 0.00, 0.58 }, { 528, 540, 456, 468, 0.45, 0.00 },
        { 528, 540, 480, 492, 0.00, 0.93 },
        slope = true, up = { { 511.9, 265.2, 510.7, 230.3 } },
    },
    [1029592] = {
        { 488, 496, 328, 336, 0.35, 0.35 }, { 488, 496, 336, 344, 0.35, 0.35 }, { 496, 504, 336, 344, 0.35, 0.35 }, { 504, 512, 344, 352, 0.35, 0.35 }, { 504, 512, 352, 360, 0.35, 0.35 }, { 512, 520, 352, 360, 0.35, 0.35 },
        { 520, 528, 360, 368, 0.15, 0.08 }, { 520, 528, 368, 376, 0.05, 0.00 }, { 528, 536, 368, 376, -0.17, -0.18 }, { 536, 544, 376, 384, -0.17, -0.07 }, { 544, 552, 384, 392, -0.18, -0.00 }, { 552, 560, 384, 392, 0.00, -0.18 },
        { 552, 560, 392, 400, -0.18, 0.00 }, { 560, 568, 392, 400, 0.00, -0.18 }, { 560, 568, 400, 408, -0.17, 0.00 }, { 568, 576, 256, 264, 0.00, -0.17 }, { 568, 576, 264, 272, -0.18, -0.18 }, { 568, 576, 272, 280, -0.18, -0.18 },
        { 568, 576, 280, 288, -0.18, -0.18 }, { 568, 576, 288, 296, -0.18, -0.00 }, { 568, 576, 400, 408, -0.17, -0.11 }, { 576, 584, 248, 256, -0.17, -0.18 }, { 576, 584, 256, 264, -0.18, -0.00 }, { 576, 584, 392, 400, 0.00, -0.16 },
        { 576, 584, 400, 408, -0.18, -0.11 }, { 584, 592, 240, 248, -0.00, -0.18 }, { 584, 592, 248, 256, -0.18, 0.00 }, { 584, 592, 384, 392, 0.00, -0.13 }, { 584, 592, 392, 400, -0.18, -0.18 }, { 592, 600, 232, 240, -0.04, -0.18 },
        { 592, 600, 240, 248, -0.18, -0.18 }, { 592, 600, 248, 256, -0.16, 0.00 }, { 592, 600, 376, 384, -0.00, -0.18 }, { 592, 600, 384, 392, -0.18, -0.13 }, { 600, 608, 216, 224, 0.00, -0.16 }, { 600, 608, 224, 232, -0.18, -0.18 },
        { 600, 608, 232, 240, -0.13, 0.00 }, { 600, 608, 248, 256, -0.01, -0.18 }, { 600, 608, 256, 264, -0.05, 0.00 }, { 600, 608, 376, 384, -0.18, -0.01 }, { 608, 616, 216, 224, -0.18, -0.16 }, { 608, 616, 256, 264, -0.13, -0.18 },
        { 608, 616, 264, 272, -0.14, 0.00 }, { 608, 616, 368, 376, -0.00, -0.18 }, { 608, 616, 376, 384, -0.18, 0.00 }, { 616, 624, 200, 208, 0.00, -0.16 }, { 616, 624, 208, 216, -0.18, -0.17 }, { 616, 624, 264, 272, -0.00, -0.18 },
        { 616, 624, 272, 280, -0.18, -0.00 }, { 616, 624, 344, 352, 0.00, -0.07 }, { 616, 624, 352, 360, -0.18, -0.18 }, { 616, 624, 360, 368, -0.18, -0.18 }, { 616, 624, 368, 376, -0.18, -0.06 }, { 624, 632, 192, 200, 0.00, -0.14 },
        { 624, 632, 200, 208, -0.18, -0.17 }, { 632, 640, 192, 200, -0.18, -0.17 }, { 640, 648, 176, 184, 0.00, -0.18 }, { 640, 648, 184, 192, -0.18, -0.13 }, { 648, 656, 168, 176, -0.00, -0.18 }, { 648, 656, 176, 184, -0.18, -0.04 },
        { 648, 656, 296, 304, 0.12, 0.18 }, { 648, 656, 304, 312, 0.22, 0.34 }, { 656, 664, 160, 168, -0.17, -0.18 }, { 656, 664, 168, 176, -0.18, -0.00 }, { 656, 664, 304, 312, 0.51, 0.69 }, { 664, 672, 152, 160, -0.14, -0.18 },
        { 664, 672, 160, 168, -0.18, -0.01 }, { 664, 672, 312, 320, 1.03, 1.08 }, { 672, 680, 144, 152, -0.18, -0.17 }, { 672, 680, 312, 320, 1.20, 1.20 },
        slope = true, up = { { 645.3, 296.2, 668.1, 315.2 } },
    },
    -- 지하감옥 (2026-12-31 · 높이는 어림): 입구가 높고 양쪽 복도로 내려가요
    [225] = {
        { 216, 224, 168, 176, 0.20, 0.20, x = 1 }, { 224, 232, 168, 176, 0.20, 0.20, x = 1 }, { 224, 232, 176, 184, 0.20, 0.20, x = 1 }, { 232, 240, 176, 184, 0.20, 0.20, x = 1 }, { 232, 240, 184, 192, 0.20, 0.20, x = 1 },
        { 240, 248, 184, 192, 0.20, 0.20, x = 1 }, { 248, 256, 184, 192, 0.20, 0.20, x = 1 }, { 248, 256, 192, 200, 0.20, 0.20, x = 1 }, { 256, 264, 192, 200, 0.20, 0.20, x = 1 }, { 264, 272, 200, 208, 0.20, 0.20, x = 1 },
        { 272, 280, 200, 208, 0.20, 0.20, x = 1 }, { 280, 288, 200, 208, 0.20, 0.20, x = 1 }, { 280, 288, 208, 216, 0.20, 0.20, x = 1 }, { 288, 296, 208, 216, 0.20, 0.20, x = 1 }, { 296, 304, 208, 216, 0.20, 0.20, x = 1 },
        { 304, 312, 208, 216, 0.20, 0.20, x = 1 }, { 304, 312, 216, 224, 0.20, 0.20, x = 1 }, { 312, 320, 216, 224, 0.20, 0.20, x = 1 }, { 320, 328, 216, 224, 0.20, 0.20, x = 1 }, { 328, 336, 216, 224, 0.20, 0.20, x = 1 },
        { 328, 336, 224, 232, 0.20, 0.20, x = 1 }, { 336, 344, 224, 232, 0.20, 0.20, x = 1 }, { 344, 352, 224, 232, 0.20, 0.20, x = 1 }, { 352, 360, 224, 232, 0.20, 0.20, x = 1 }, { 352, 360, 232, 240, 0.20, 0.20, x = 1 },
        { 360, 368, 232, 240, 0.20, 0.20, x = 1 }, { 368, 376, 232, 240, 0.20, 0.20, x = 1 }, { 376, 384, 232, 240, 0.20, 0.20, x = 1 }, { 384, 392, 232, 240, 0.20, 0.20, x = 1 }, { 392, 400, 232, 240, 0.20, 0.20, x = 1 },
        { 400, 408, 232, 240, 0.20, 0.20, x = 1 }, { 400, 408, 240, 248, 0.20, 0.20, x = 1 }, { 408, 416, 240, 248, 0.20, 0.20, x = 1 }, { 416, 424, 240, 248, 0.20, 0.26, x = 1 }, { 424, 432, 240, 248, 0.26, 0.32, x = 1 },
        { 432, 440, 240, 248, 0.32, 0.38, x = 1 }, { 440, 448, 240, 248, 0.38, 0.43, x = 1 }, { 448, 456, 240, 248, 0.43, 0.49, x = 1 }, { 456, 464, 240, 248, 0.49, 0.55, x = 1 }, { 464, 472, 240, 248, 0.55, 0.55, x = 1 },
        { 472, 480, 240, 248, 0.55, 0.55, x = 1 }, { 480, 488, 240, 248, 0.55, 0.55, x = 1 }, { 488, 496, 232, 240, 0.55, 0.55, x = 1 }, { 488, 496, 240, 248, 0.55, 0.55, x = 1 }, { 496, 504, 136, 144, 0.55, 0.55, x = 1 },
        { 496, 504, 144, 152, 0.55, 0.55, x = 1 }, { 496, 504, 152, 160, 0.55, 0.55, x = 1 }, { 496, 504, 160, 168, 0.55, 0.55, x = 1 }, { 496, 504, 168, 176, 0.55, 0.55, x = 1 }, { 496, 504, 176, 184, 0.55, 0.55, x = 1 },
        { 496, 504, 184, 192, 0.55, 0.55, x = 1 }, { 496, 504, 192, 200, 0.55, 0.55, x = 1 }, { 496, 504, 200, 208, 0.55, 0.55, x = 1 }, { 496, 504, 208, 216, 0.55, 0.55, x = 1 }, { 496, 504, 216, 224, 0.55, 0.55, x = 1 },
        { 496, 504, 224, 232, 0.55, 0.55, x = 1 }, { 496, 504, 232, 240, 0.55, 0.55, x = 1 }, { 496, 504, 240, 248, 0.55, 0.55, x = 1 }, { 496, 504, 264, 272, 0.55, 0.55, x = 1 }, { 496, 504, 296, 304, 0.55, 0.55, x = 1 },
        { 496, 504, 320, 328, 0.55, 0.55, x = 1 }, { 496, 504, 352, 360, 0.55, 0.55, x = 1 }, { 496, 504, 384, 392, 0.55, 0.55, x = 1 }, { 496, 504, 392, 400, 0.60, 0.60, x = 1 }, { 496, 504, 408, 416, 0.75, 0.75, x = 1 },
        { 496, 504, 416, 424, 0.85, 0.85, x = 1 }, { 496, 504, 440, 448, 0.85, 0.85, x = 1 }, { 496, 504, 472, 480, 0.85, 0.85, x = 1 }, { 496, 504, 488, 496, 0.85, 0.85, x = 1 }, { 496, 504, 504, 512, 1.05, 1.05, x = 1 },
        { 496, 504, 520, 528, 1.25, 1.25, x = 1 }, { 496, 504, 528, 536, 1.45, 1.45, x = 1 }, { 512, 520, 240, 248, 0.55, 0.55, x = 1 }, { 520, 528, 240, 248, 0.55, 0.55, x = 1 }, { 528, 536, 240, 248, 0.55, 0.55, x = 1 },
        { 536, 544, 240, 248, 0.55, 0.49, x = 1 }, { 544, 552, 240, 248, 0.49, 0.43, x = 1 }, { 552, 560, 240, 248, 0.43, 0.38, x = 1 }, { 560, 568, 240, 248, 0.38, 0.32, x = 1 }, { 568, 576, 240, 248, 0.32, 0.26, x = 1 },
        { 576, 584, 240, 248, 0.26, 0.20, x = 1 }, { 584, 592, 240, 248, 0.20, 0.20, x = 1 }, { 592, 600, 240, 248, 0.20, 0.20, x = 1 }, { 600, 608, 240, 248, 0.20, 0.20, x = 1 }, { 608, 616, 240, 248, 0.20, 0.20, x = 1 },
        { 616, 624, 240, 248, 0.20, 0.20, x = 1 }, { 624, 632, 240, 248, 0.20, 0.20, x = 1 }, { 632, 640, 240, 248, 0.20, 0.20, x = 1 }, { 640, 648, 240, 248, 0.20, 0.20, x = 1 }, { 648, 656, 240, 248, 0.20, 0.20, x = 1 },
        { 656, 664, 240, 248, 0.20, 0.20, x = 1 }, { 656, 664, 248, 256, 0.20, 0.20, x = 1 }, { 664, 672, 248, 256, 0.20, 0.20, x = 1 }, { 672, 680, 240, 248, 0.20, 0.20, x = 1 }, { 672, 680, 248, 256, 0.20, 0.20, x = 1 },
        { 680, 688, 224, 232, 0.20, 0.20, x = 1 }, { 680, 688, 232, 240, 0.20, 0.20, x = 1 }, { 680, 688, 240, 248, 0.20, 0.20, x = 1 }, { 680, 688, 248, 256, 0.20, 0.20, x = 1 }, { 688, 696, 192, 200, 0.20, 0.20, x = 1 },
        { 688, 696, 200, 208, 0.20, 0.20, x = 1 }, { 688, 696, 208, 216, 0.20, 0.20, x = 1 }, { 688, 696, 216, 224, 0.20, 0.20, x = 1 }, { 688, 696, 224, 232, 0.20, 0.20, x = 1 }, { 688, 696, 248, 256, 0.20, 0.20, x = 1 },
        { 696, 704, 256, 264, 0.20, 0.20, x = 1 }, { 704, 712, 256, 264, 0.20, 0.20, x = 1 }, { 712, 720, 256, 264, 0.20, 0.20, x = 1 }, { 712, 720, 264, 272, 0.20, 0.20, x = 1 }, { 720, 728, 264, 272, 0.20, 0.20, x = 1 },
        { 728, 736, 264, 272, 0.20, 0.20, x = 1 }, { 728, 736, 272, 280, 0.20, 0.20, x = 1 }, { 736, 744, 272, 280, 0.20, 0.20, x = 1 }, { 736, 744, 280, 288, 0.20, 0.20, x = 1 }, { 744, 752, 280, 288, 0.20, 0.20, x = 1 },
        { 752, 760, 280, 288, 0.20, 0.20, x = 1 }, { 752, 760, 288, 296, 0.20, 0.20, x = 1 }, { 760, 768, 288, 296, 0.20, 0.20, x = 1 }, { 768, 776, 296, 304, 0.20, 0.20, x = 1 }, { 776, 784, 296, 304, 0.20, 0.20, x = 1 },
        { 784, 792, 304, 312, 0.20, 0.20, x = 1 }, { 792, 800, 304, 312, 0.20, 0.20, x = 1 }, { 800, 808, 312, 320, 0.20, 0.20, x = 1 }, { 808, 816, 312, 320, 0.20, 0.20, x = 1 }, { 816, 824, 312, 320, 0.20, 0.20, x = 1 },
        { 816, 824, 320, 328, 0.20, 0.20, x = 1 }, { 824, 832, 320, 328, 0.20, 0.20, x = 1 }, { 832, 840, 320, 328, 0.20, 0.20, x = 1 }, { 832, 840, 328, 336, 0.20, 0.20, x = 1 }, { 840, 848, 328, 336, 0.20, 0.20, x = 1 },
        { 848, 856, 336, 344, 0.20, 0.20, x = 1 }, { 856, 864, 336, 344, 0.20, 0.20, x = 1 },
        slope = true, up = { { 500.9, 495.9, 500.9, 526.4 }, { 500.9, 393.8, 500.9, 422.0 }, { 420.5, 242.5, 461.8, 242.5 }, { 583.5, 242.5, 537.9, 242.5 } },
    },
    -- 가시덩굴우리 (2026-12-31 · 높이는 어림): 아래 도랑 · 언덕 · 구름다리 · 동굴
    [301] = {
        { 48, 56, 384, 392, 1.05, 1.05, x = 1 }, { 48, 56, 392, 400, 1.05, 1.05, x = 1 }, { 48, 56, 400, 408, 1.05, 1.04, x = 1 }, { 48, 56, 408, 416, 1.05, 1.05, x = 1 }, { 48, 56, 416, 424, 1.05, 1.05, x = 1 },
        { 56, 64, 376, 384, 1.05, 1.05, x = 1 }, { 56, 64, 384, 392, 1.05, 1.04, x = 1 }, { 56, 64, 392, 400, 1.04, 1.04, x = 1 }, { 56, 64, 400, 408, 1.04, 1.04, x = 1 }, { 56, 64, 408, 416, 1.05, 1.04, x = 1 },
        { 56, 64, 416, 424, 1.05, 1.04, x = 1 }, { 56, 64, 424, 432, 1.05, 1.04, x = 1 }, { 56, 64, 432, 440, 1.05, 1.05, x = 1 }, { 64, 72, 368, 376, 1.02, 0.90, x = 1 }, { 64, 72, 376, 384, 1.05, 1.03, x = 1 },
        { 64, 72, 384, 392, 1.04, 1.04, x = 1 }, { 64, 72, 416, 424, 1.04, 1.04, x = 1 }, { 64, 72, 424, 432, 1.04, 1.04, x = 1 }, { 64, 72, 432, 440, 1.05, 1.04, x = 1 }, { 64, 72, 440, 448, 1.05, 1.04, x = 1 },
        { 64, 72, 448, 456, 1.09, 1.04, x = 1 }, { 72, 80, 360, 368, 0.93, 0.96, x = 1 }, { 72, 80, 368, 376, 0.90, 0.92, x = 1 }, { 72, 80, 384, 392, 1.03, 1.03, x = 1 }, { 72, 80, 432, 440, 1.04, 1.04, x = 1 },
        { 72, 80, 440, 448, 1.04, 1.04, x = 1 }, { 72, 80, 448, 456, 1.04, 1.04, x = 1 }, { 80, 88, 344, 352, 1.07, 1.10, x = 1 }, { 80, 88, 352, 360, 1.01, 1.04, x = 1 }, { 80, 88, 376, 384, 1.03, 1.03, x = 1 },
        { 80, 88, 384, 392, 1.03, 1.03, x = 1 }, { 88, 96, 328, 336, 1.17, 1.17, x = 1 }, { 88, 96, 336, 344, 1.15, 1.16, x = 1 }, { 88, 96, 376, 384, 1.03, 1.03, x = 1 }, { 96, 104, 184, 192, 1.39, 1.40, x = 1 },
        { 96, 104, 192, 200, 1.39, 1.39, x = 1 }, { 96, 104, 304, 312, 1.20, 1.21, x = 1 }, { 96, 104, 312, 320, 1.19, 1.20, x = 1 }, { 96, 104, 320, 328, 1.18, 1.19, x = 1 }, { 96, 104, 376, 384, 1.03, 1.03, x = 1 },
        { 104, 112, 192, 200, 1.39, 1.41, x = 1 }, { 104, 112, 200, 208, 1.37, 1.39, x = 1 }, { 104, 112, 272, 280, 1.25, 1.25, x = 1 }, { 104, 112, 280, 288, 1.24, 1.24, x = 1 }, { 104, 112, 288, 296, 1.23, 1.23, x = 1 },
        { 104, 112, 296, 304, 1.22, 1.22, x = 1 }, { 104, 112, 368, 376, 1.03, 1.03, x = 1 }, { 104, 112, 376, 384, 1.03, 1.03, x = 1 }, { 112, 120, 200, 208, 1.39, 1.43, x = 1 }, { 112, 120, 208, 216, 1.36, 1.40, x = 1 },
        { 112, 120, 216, 224, 1.35, 1.35, x = 1 }, { 112, 120, 248, 256, 1.29, 1.29, x = 1 }, { 112, 120, 256, 264, 1.28, 1.28, x = 1 }, { 112, 120, 264, 272, 1.27, 1.27, x = 1 }, { 112, 120, 272, 280, 1.26, 1.26, x = 1 },
        { 112, 120, 368, 376, 1.03, 1.03, x = 1 }, { 120, 128, 208, 216, 1.41, 1.45, x = 1 }, { 120, 128, 216, 224, 1.35, 1.43, x = 1 }, { 120, 128, 224, 232, 1.33, 1.36, x = 1 }, { 120, 128, 232, 240, 1.31, 1.32, x = 1 },
        { 120, 128, 240, 248, 1.30, 1.31, x = 1 }, { 120, 128, 248, 256, 1.29, 1.30, x = 1 }, { 120, 128, 368, 376, 1.03, 1.03, x = 1 }, { 128, 136, 216, 224, 1.45, 1.47, x = 1 }, { 128, 136, 224, 232, 1.38, 1.48, x = 1 },
        { 128, 136, 368, 376, 1.03, 1.03, x = 1 }, { 136, 144, 224, 232, 1.48, 1.50, x = 1 }, { 136, 144, 232, 240, 1.49, 1.51, x = 1 }, { 136, 144, 368, 376, 1.03, 1.03, x = 1 }, { 144, 152, 232, 240, 1.51, 1.52, x = 1 },
        { 144, 152, 240, 248, 1.51, 1.53, x = 1 }, { 144, 152, 368, 376, 1.03, 1.03, x = 1 }, { 152, 160, 240, 248, 1.53, 1.55, x = 1 }, { 152, 160, 368, 376, 1.03, 1.03, x = 1 }, { 160, 168, 240, 248, 1.56, 1.59, x = 1 },
        { 160, 168, 368, 376, 1.02, 1.02, x = 1 }, { 168, 176, 240, 248, 1.59, 1.63, x = 1 }, { 168, 176, 368, 376, 1.02, 1.02, x = 1 }, { 176, 184, 240, 248, 1.63, 1.67, x = 1 }, { 176, 184, 368, 376, 1.02, 1.02, x = 1 },
        { 184, 192, 232, 240, 1.69, 1.70, x = 1 }, { 184, 192, 240, 248, 1.68, 1.70, x = 1 }, { 184, 192, 368, 376, 1.02, 1.02, x = 1 }, { 192, 200, 224, 232, 1.72, 1.70, x = 1 }, { 192, 200, 232, 240, 1.70, 1.70, x = 1 },
        { 192, 200, 360, 368, 1.02, 1.02, x = 1 }, { 192, 200, 368, 376, 1.02, 1.02, x = 1 }, { 200, 208, 224, 232, 1.70, 1.70, x = 1 }, { 200, 208, 352, 360, 1.02, 1.02, x = 1 }, { 200, 208, 360, 368, 1.02, 1.02, x = 1 },
        { 208, 216, 224, 232, 1.70, 1.70, x = 1 }, { 208, 216, 336, 344, 1.03, 1.03, x = 1 }, { 208, 216, 344, 352, 1.03, 0.99, x = 1 }, { 216, 224, 224, 232, 1.70, 1.70, x = 1 }, { 216, 224, 320, 328, 1.05, 1.05, x = 1 },
        { 216, 224, 328, 336, 1.04, 1.04, x = 1 }, { 216, 224, 336, 344, 1.03, 1.01, x = 1 }, { 224, 232, 216, 224, 1.70, 1.70, x = 1 }, { 224, 232, 320, 328, 1.05, 1.05, x = 1 }, { 232, 240, 208, 216, 1.68, 1.59, x = 1 },
        { 232, 240, 216, 224, 1.70, 1.65, x = 1 }, { 232, 240, 320, 328, 1.05, 1.10, x = 1 }, { 240, 248, 208, 216, 1.57, 1.47, x = 1 }, { 240, 248, 320, 328, 1.10, 1.10, x = 1 }, { 248, 256, 208, 216, 1.46, 1.28, x = 1 },
        { 248, 256, 320, 328, 1.10, 1.10, x = 1 }, { 256, 264, 208, 216, 1.26, 0.90, x = 1 }, { 256, 264, 320, 328, 1.10, 1.10, x = 1 }, { 264, 272, 208, 216, 0.84, 0.54, x = 1 }, { 264, 272, 320, 328, 1.10, 1.10, x = 1 },
        { 272, 280, 208, 216, 0.48, 0.23, x = 1 }, { 272, 280, 320, 328, 1.10, 1.10, x = 1 }, { 280, 288, 208, 216, 0.22, 0.20, x = 1 }, { 280, 288, 320, 328, 1.10, 1.10, x = 1 }, { 288, 296, 208, 216, 0.20, 0.19, x = 1 },
        { 288, 296, 224, 232, 0.10, 0.11, x = 1 }, { 288, 296, 232, 240, 0.08, 0.08, x = 1 }, { 288, 296, 240, 248, 0.05, 0.06, x = 1 }, { 288, 296, 248, 256, 0.03, 0.03, x = 1 }, { 288, 296, 256, 264, 0.03, 0.05, x = 1 },
        { 288, 296, 264, 272, 0.03, 0.03, x = 1 }, { 288, 296, 320, 328, 1.10, 1.10, x = 1 }, { 296, 304, 208, 216, 0.19, 0.18, x = 1 }, { 296, 304, 216, 224, 0.14, 0.14, x = 1 }, { 296, 304, 224, 232, 0.11, 0.12, x = 1 },
        { 296, 304, 264, 272, 0.03, 0.12, x = 1 }, { 296, 304, 272, 280, 0.02, 0.02, x = 1 }, { 296, 304, 320, 328, 1.10, 1.10, x = 1 }, { 304, 312, 208, 216, 0.18, 0.17, x = 1 }, { 304, 312, 216, 224, 0.14, 0.14, x = 1 },
        { 304, 312, 272, 280, 0.02, 0.02, x = 1 }, { 304, 312, 280, 288, 0.02, 0.02, x = 1 }, { 304, 312, 320, 328, 1.10, 1.10, x = 1 }, { 312, 320, 208, 216, 0.17, 0.16, x = 1 }, { 312, 320, 280, 288, 0.02, 0.02, x = 1 },
        { 312, 320, 320, 328, 1.10, 1.06, x = 1 }, { 312, 320, 328, 336, 1.06, 1.05, x = 1 }, { 320, 328, 200, 208, 0.18, 0.18, x = 1 }, { 320, 328, 208, 216, 0.16, 0.16, x = 1 }, { 320, 328, 328, 336, 1.05, 1.10, x = 1 },
        { 328, 336, 200, 208, 0.18, 0.17, x = 1 }, { 328, 336, 208, 216, 0.16, 0.16, x = 1 }, { 328, 336, 328, 336, 1.10, 1.10, x = 1 }, { 336, 344, 200, 208, 0.17, 0.17, x = 1 }, { 336, 344, 208, 216, 0.16, 0.17, x = 1 },
        { 336, 344, 328, 336, 1.10, 1.10, x = 1 }, { 344, 352, 200, 208, 0.17, 0.17, x = 1 }, { 344, 352, 336, 344, 1.10, 1.10, x = 1 }, { 352, 360, 336, 344, 1.10, 1.10, x = 1 }, { 360, 368, 336, 344, 1.10, 1.10, x = 1 },
        { 368, 376, 336, 344, 1.10, 1.10, x = 1 }, { 368, 376, 344, 352, 1.10, 1.10, x = 1 }, { 376, 384, 344, 352, 1.10, 1.10, x = 1 }, { 384, 392, 344, 352, 1.10, 1.10, x = 1 }, { 392, 400, 344, 352, 1.10, 1.10, x = 1 },
        { 392, 400, 352, 360, 1.10, 1.05, x = 1 }, { 400, 408, 352, 360, 1.03, 1.03, x = 1 }, { 408, 416, 352, 360, 1.03, 1.03, x = 1 }, { 416, 424, 352, 360, 1.03, 1.02, x = 1 }, { 416, 424, 360, 368, 1.03, 1.03, x = 1 },
        { 424, 432, 360, 368, 1.03, 1.02, x = 1 }, { 424, 432, 368, 376, 1.02, 1.02, x = 1 }, { 432, 440, 344, 352, 1.04, 1.10, x = 1 }, { 432, 440, 352, 360, 1.02, 1.02, x = 1 }, { 432, 440, 360, 368, 1.02, 1.02, x = 1 },
        { 432, 440, 368, 376, 1.02, 1.02, x = 1 }, { 440, 448, 336, 344, 1.10, 1.10, x = 1 }, { 440, 448, 344, 352, 1.10, 1.04, x = 1 }, { 440, 448, 368, 376, 1.02, 1.02, x = 1 }, { 448, 456, 320, 328, 0.00, 1.10, x = 1 },
        { 448, 456, 328, 336, 1.10, 1.10, x = 1 }, { 456, 464, 320, 328, 1.10, 1.10, x = 1 }, { 456, 464, 328, 336, 1.10, 1.10, x = 1 }, { 464, 472, 312, 320, 0.82, 1.10, x = 1 }, { 464, 472, 320, 328, 1.10, 1.10, x = 1 },
        { 464, 472, 344, 352, 0.04, 0.00, x = 1 }, { 464, 472, 392, 400, 0.05, 0.00, x = 1 }, { 472, 480, 304, 312, 1.10, 1.11, x = 1 }, { 472, 480, 312, 320, 1.10, 1.10, x = 1 }, { 472, 480, 360, 368, 0.03, 0.00, x = 1 },
        { 472, 480, 384, 392, 0.07, 0.00, x = 1 }, { 480, 488, 296, 304, 1.11, 1.11, x = 1 }, { 480, 488, 304, 312, 1.11, 1.11, x = 1 }, { 488, 496, 296, 304, 1.11, 1.11, x = 1 }, { 496, 504, 296, 304, 1.11, 1.10, x = 1 },
        { 504, 512, 296, 304, 1.10, 1.10, x = 1 }, { 512, 520, 296, 304, 1.10, 1.05, x = 1 }, { 520, 528, 288, 296, 0.08, 0.03, x = 1 }, { 520, 528, 296, 304, 1.04, 0.65, x = 1 }, { 528, 536, 296, 304, 0.56, 0.83, x = 1 },
        { 528, 536, 304, 312, 0.22, 0.03, x = 1 }, { 536, 544, 288, 296, 0.96, 1.12, x = 1 }, { 536, 544, 296, 304, 0.90, 1.08, x = 1 }, { 536, 544, 304, 312, 0.04, 0.21, x = 1 }, { 544, 552, 288, 296, 1.12, 1.13, x = 1 },
        { 552, 560, 288, 296, 1.13, 1.14, x = 1 }, { 560, 568, 280, 288, 1.15, 1.16, x = 1 }, { 560, 568, 288, 296, 1.14, 1.15, x = 1 }, { 568, 576, 200, 208, 1.27, 1.27, x = 1 }, { 568, 576, 208, 216, 1.27, 1.27, x = 1 },
        { 568, 576, 216, 224, 1.26, 1.26, x = 1 }, { 568, 576, 224, 232, 1.25, 1.25, x = 1 }, { 568, 576, 272, 280, 1.17, 1.18, x = 1 }, { 568, 576, 280, 288, 1.16, 1.17, x = 1 }, { 576, 584, 200, 208, 1.27, 1.25, x = 1 },
        { 576, 584, 224, 232, 1.25, 1.24, x = 1 }, { 576, 584, 232, 240, 1.24, 1.23, x = 1 }, { 576, 584, 240, 248, 1.23, 1.22, x = 1 }, { 576, 584, 248, 256, 1.21, 1.21, x = 1 }, { 576, 584, 256, 264, 1.20, 1.20, x = 1 },
        { 576, 584, 264, 272, 1.19, 1.19, x = 1 }, { 576, 584, 272, 280, 1.18, 1.18, x = 1 }, { 584, 592, 200, 208, 1.25, 1.24, x = 1 }, { 592, 600, 200, 208, 1.24, 1.22, x = 1 }, { 600, 608, 200, 208, 1.22, 1.21, x = 1 },
        { 608, 616, 200, 208, 1.20, 1.19, x = 1 }, { 608, 616, 208, 216, 1.20, 1.19, x = 1 }, { 616, 624, 208, 216, 1.19, 1.17, x = 1 }, { 624, 632, 208, 216, 1.17, 1.16, x = 1 }, { 632, 640, 216, 224, 1.15, 1.14, x = 1 },
        { 632, 640, 472, 480, 0.01, 0.04, x = 1 }, { 632, 640, 480, 488, 0.01, 0.03, x = 1 }, { 640, 648, 216, 224, 1.13, 1.12, x = 1 }, { 640, 648, 224, 232, 1.12, 1.11, x = 1 }, { 640, 648, 472, 480, 0.04, 0.07, x = 1 },
        { 640, 648, 480, 488, 0.04, 0.07, x = 1 }, { 648, 656, 224, 232, 1.11, 1.10, x = 1 }, { 648, 656, 232, 240, 1.11, 1.10, x = 1 }, { 648, 656, 392, 400, 0.01, 0.04, x = 1 }, { 648, 656, 472, 480, 0.08, 0.11, x = 1 },
        { 656, 664, 232, 240, 1.10, 1.10, x = 1 }, { 656, 664, 392, 400, 0.04, 0.08, x = 1 }, { 656, 664, 464, 472, 0.11, 0.14, x = 1 }, { 656, 664, 472, 480, 0.11, 0.14, x = 1 }, { 664, 672, 240, 248, 1.10, 1.09, x = 1 },
        { 664, 672, 400, 408, 0.10, 0.13, x = 1 }, { 664, 672, 464, 472, 0.15, 0.17, x = 1 }, { 664, 672, 472, 480, 0.14, 0.17, x = 1 }, { 672, 680, 240, 248, 1.09, 1.09, x = 1 }, { 672, 680, 400, 408, 0.14, 0.17, x = 1 },
        { 672, 680, 408, 416, 0.16, 0.19, x = 1 }, { 672, 680, 464, 472, 0.18, 0.22, x = 1 }, { 672, 680, 472, 480, 0.17, 0.20, x = 1 }, { 680, 688, 248, 256, 1.09, 1.09, x = 1 }, { 680, 688, 408, 416, 0.19, 0.22, x = 1 },
        { 680, 688, 456, 464, 0.27, 0.37, x = 1 }, { 680, 688, 464, 472, 0.23, 0.29, x = 1 }, { 688, 696, 248, 256, 1.09, 1.08, x = 1 }, { 688, 696, 408, 416, 0.23, 0.25, x = 1 }, { 688, 696, 416, 424, 0.25, 0.28, x = 1 },
        { 688, 696, 456, 464, 0.38, 0.45, x = 1 }, { 688, 696, 464, 472, 0.30, 0.35, x = 1 }, { 696, 704, 256, 264, 1.08, 1.08, x = 1 }, { 696, 704, 416, 424, 0.28, 0.31, x = 1 }, { 696, 704, 424, 432, 0.31, 0.35, x = 1 },
        { 696, 704, 456, 464, 0.46, 0.48, x = 1 }, { 704, 712, 264, 272, 1.08, 1.07, x = 1 }, { 704, 712, 424, 432, 0.36, 0.43, x = 1 }, { 704, 712, 432, 440, 0.44, 0.52, x = 1 }, { 704, 712, 448, 456, 0.65, 0.63, x = 1 },
        { 704, 712, 456, 464, 0.48, 0.50, x = 1 }, { 712, 720, 264, 272, 1.07, 1.07, x = 1 }, { 712, 720, 432, 440, 0.53, 0.59, x = 1 }, { 712, 720, 440, 448, 0.61, 0.65, x = 1 }, { 712, 720, 448, 456, 0.63, 0.68, x = 1 },
        { 720, 728, 216, 224, 1.19, 1.18, x = 1 }, { 720, 728, 224, 232, 1.19, 1.18, x = 1 }, { 720, 728, 232, 240, 1.18, 1.18, x = 1 }, { 720, 728, 264, 272, 1.07, 1.07, x = 1 }, { 720, 728, 272, 280, 1.07, 1.07, x = 1 },
        { 720, 728, 440, 448, 0.67, 0.71, x = 1 }, { 720, 728, 448, 456, 0.69, 0.70, x = 1 }, { 728, 736, 216, 224, 1.18, 1.18, x = 1 }, { 728, 736, 232, 240, 1.18, 1.17, x = 1 }, { 728, 736, 272, 280, 1.07, 1.06, x = 1 },
        { 728, 736, 440, 448, 0.71, 0.72, x = 1 }, { 736, 744, 216, 224, 1.18, 1.17, x = 1 }, { 736, 744, 240, 248, 1.17, 1.16, x = 1 }, { 736, 744, 280, 288, 1.06, 1.06, x = 1 }, { 736, 744, 440, 448, 0.72, 0.72, x = 1 },
        { 744, 752, 216, 224, 1.17, 1.16, x = 1 }, { 744, 752, 240, 248, 1.16, 1.15, x = 1 }, { 744, 752, 248, 256, 1.16, 1.15, x = 1 }, { 744, 752, 280, 288, 1.06, 1.06, x = 1 }, { 744, 752, 288, 296, 1.06, 1.05, x = 1 },
        { 744, 752, 432, 440, 0.73, 0.74, x = 1 }, { 752, 760, 216, 224, 1.16, 1.15, x = 1 }, { 752, 760, 248, 256, 1.15, 1.14, x = 1 }, { 752, 760, 288, 296, 1.05, 1.05, x = 1 }, { 752, 760, 296, 304, 1.05, 1.05, x = 1 },
        { 752, 760, 432, 440, 0.74, 0.74, x = 1 }, { 760, 768, 216, 224, 1.15, 1.15, x = 1 }, { 760, 768, 224, 232, 1.15, 1.14, x = 1 }, { 760, 768, 248, 256, 1.14, 1.14, x = 1 }, { 760, 768, 256, 264, 1.14, 1.13, x = 1 },
        { 760, 768, 296, 304, 1.05, 1.05, x = 1 }, { 760, 768, 304, 312, 1.05, 1.04, x = 1 }, { 760, 768, 424, 432, 0.75, 0.76, x = 1 }, { 760, 768, 432, 440, 0.75, 0.75, x = 1 }, { 768, 776, 224, 232, 1.14, 1.14, x = 1 },
        { 768, 776, 256, 264, 1.13, 1.13, x = 1 }, { 768, 776, 304, 312, 1.04, 1.04, x = 1 }, { 768, 776, 312, 320, 1.04, 1.04, x = 1 }, { 768, 776, 424, 432, 0.76, 0.77, x = 1 }, { 776, 784, 232, 240, 1.13, 1.12, x = 1 },
        { 776, 784, 256, 264, 1.12, 1.12, x = 1 }, { 776, 784, 264, 272, 1.12, 1.11, x = 1 }, { 776, 784, 312, 320, 1.04, 1.04, x = 1 }, { 776, 784, 320, 328, 1.04, 1.03, x = 1 }, { 776, 784, 424, 432, 0.77, 0.77, x = 1 },
        { 784, 792, 232, 240, 1.12, 1.12, x = 1 }, { 784, 792, 240, 248, 1.12, 1.11, x = 1 }, { 784, 792, 264, 272, 1.11, 1.11, x = 1 }, { 784, 792, 320, 328, 1.03, 1.03, x = 1 }, { 784, 792, 328, 336, 1.03, 1.03, x = 1 },
        { 784, 792, 416, 424, 0.78, 0.79, x = 1 }, { 792, 800, 240, 248, 1.11, 1.11, x = 1 }, { 792, 800, 264, 272, 1.11, 1.10, x = 1 }, { 792, 800, 272, 280, 1.10, 1.10, x = 1 }, { 792, 800, 328, 336, 1.03, 1.03, x = 1 },
        { 792, 800, 408, 416, 0.80, 0.80, x = 1 }, { 792, 800, 416, 424, 0.79, 0.79, x = 1 }, { 800, 808, 248, 256, 1.10, 1.10, x = 1 }, { 800, 808, 272, 280, 1.10, 1.09, x = 1 }, { 800, 808, 280, 288, 1.09, 1.09, x = 1 },
        { 800, 808, 336, 344, 1.02, 1.02, x = 1 }, { 800, 808, 408, 416, 0.80, 0.81, x = 1 }, { 808, 816, 248, 256, 1.09, 1.09, x = 1 }, { 808, 816, 256, 264, 1.09, 1.08, x = 1 }, { 808, 816, 280, 288, 1.09, 1.08, x = 1 },
        { 808, 816, 288, 296, 1.08, 1.07, x = 1 }, { 808, 816, 328, 336, 1.03, 1.03, x = 1 }, { 808, 816, 336, 344, 1.02, 1.03, x = 1 }, { 808, 816, 344, 352, 1.02, 1.02, x = 1 }, { 808, 816, 400, 408, 0.81, 0.82, x = 1 },
        { 816, 824, 256, 264, 1.08, 1.08, x = 1 }, { 816, 824, 288, 296, 1.07, 1.07, x = 1 }, { 816, 824, 296, 304, 1.07, 1.06, x = 1 }, { 816, 824, 304, 312, 1.06, 1.06, x = 1 }, { 816, 824, 312, 320, 1.05, 1.05, x = 1 },
        { 816, 824, 320, 328, 1.04, 1.04, x = 1 }, { 816, 824, 384, 392, 0.84, 0.84, x = 1 }, { 816, 824, 392, 400, 0.83, 0.83, x = 1 }, { 824, 832, 256, 264, 1.08, 1.07, x = 1 }, { 824, 832, 264, 272, 1.07, 1.07, x = 1 },
        { 824, 832, 360, 368, 0.87, 0.88, x = 1 }, { 824, 832, 368, 376, 0.86, 0.86, x = 1 }, { 824, 832, 376, 384, 0.85, 0.85, x = 1 }, { 824, 832, 384, 392, 0.84, 0.84, x = 1 }, { 832, 840, 264, 272, 1.07, 1.06, x = 1 },
        { 832, 840, 328, 336, 0.93, 0.92, x = 1 }, { 832, 840, 336, 344, 0.91, 0.91, x = 1 }, { 832, 840, 344, 352, 0.90, 0.90, x = 1 }, { 832, 840, 352, 360, 0.89, 0.89, x = 1 }, { 832, 840, 360, 368, 0.88, 0.88, x = 1 },
        { 840, 848, 264, 272, 1.06, 1.05, x = 1 }, { 840, 848, 272, 280, 1.06, 1.05, x = 1 }, { 840, 848, 304, 312, 0.96, 0.96, x = 1 }, { 840, 848, 312, 320, 0.95, 0.95, x = 1 }, { 840, 848, 320, 328, 0.94, 0.94, x = 1 },
        { 840, 848, 328, 336, 0.92, 0.93, x = 1 }, { 848, 856, 272, 280, 1.05, 1.04, x = 1 }, { 848, 856, 296, 304, 0.97, 0.98, x = 1 }, { 848, 856, 304, 312, 0.96, 0.97, x = 1 }, { 856, 864, 272, 280, 1.04, 1.03, x = 1 },
        { 856, 864, 288, 296, 0.99, 0.99, x = 1 }, { 856, 864, 296, 304, 0.98, 0.98, x = 1 }, { 864, 872, 272, 280, 1.03, 1.03, x = 1 }, { 864, 872, 280, 288, 1.01, 1.01, x = 1 }, { 864, 872, 288, 296, 0.99, 1.01, x = 1 },
        { 872, 880, 272, 280, 1.02, 1.02, x = 1 }, { 872, 880, 280, 288, 1.01, 1.02, x = 1 },
        slope = true, up = { { 687.0, 460.7, 717.4, 448.1 }, { 174.1, 245.8, 197.5, 228.9 } },
    },
    -- 묘지 (2026-12-31 · 높이는 어림): 지하 무덤만 내려가요
    [302] = {
        { 216, 222, 360, 366, -0.20, -0.20, x = 1 }, { 216, 222, 366, 372, -0.20, -0.20, x = 1 }, { 216, 222, 372, 378, -0.20, -0.20, x = 1 }, { 216, 222, 378, 384, -0.20, -0.20, x = 1 }, { 216, 222, 384, 390, -0.20, -0.20, x = 1 },
        { 216, 222, 390, 396, -0.20, -0.20, x = 1 }, { 222, 228, 354, 360, -0.20, -0.20, x = 1 }, { 222, 228, 360, 366, -0.20, -0.20, x = 1 }, { 222, 228, 390, 396, -0.20, -0.20, x = 1 }, { 222, 228, 396, 402, -0.20, -0.20, x = 1 },
        { 228, 234, 354, 360, -0.20, -0.20, x = 1 }, { 228, 234, 396, 402, -0.20, -0.20, x = 1 }, { 234, 240, 354, 360, -0.20, -0.20, x = 1 }, { 234, 240, 396, 402, -0.20, -0.20, x = 1 }, { 240, 246, 348, 354, -0.20, -0.20, x = 1 },
        { 240, 246, 354, 360, -0.20, -0.20, x = 1 }, { 240, 246, 360, 366, -0.20, -0.20, x = 1 }, { 240, 246, 366, 372, -0.20, -0.20, x = 1 }, { 240, 246, 396, 402, -0.20, -0.20, x = 1 }, { 246, 252, 342, 348, -0.20, -0.20, x = 1 },
        { 246, 252, 348, 354, -0.20, -0.20, x = 1 }, { 246, 252, 366, 372, -0.20, -0.17, x = 1 }, { 246, 252, 372, 378, -0.20, -0.10, x = 1 }, { 246, 252, 396, 402, -0.20, -0.20, x = 1 }, { 252, 258, 342, 348, -0.20, -0.20, x = 1 },
        { 252, 258, 372, 378, -0.10, -0.10, x = 1 }, { 252, 258, 390, 396, -0.20, -0.20, x = 1 }, { 258, 264, 342, 348, -0.20, -0.20, x = 1 }, { 258, 264, 372, 378, -0.10, -0.10, x = 1 }, { 258, 264, 390, 396, -0.20, -0.20, x = 1 },
        { 264, 270, 342, 348, -0.20, -0.18, x = 1 }, { 264, 270, 348, 354, -0.20, -0.20, x = 1 }, { 264, 270, 354, 360, -0.12, -0.12, x = 1 }, { 264, 270, 360, 366, -0.12, -0.12, x = 1 }, { 264, 270, 366, 372, -0.11, -0.12, x = 1 },
        { 264, 270, 372, 378, -0.10, -0.12, x = 1 }, { 264, 270, 378, 384, -0.10, -0.12, x = 1 }, { 264, 270, 384, 390, -0.12, -0.12, x = 1 }, { 264, 270, 390, 396, -0.20, -0.20, x = 1 }, { 270, 276, 372, 378, -0.12, -0.12, x = 1 },
        { 270, 276, 378, 384, -0.12, -0.12, x = 1 }, { 276, 282, 372, 378, -0.09, 0.00, x = 1 },
        slope = true, up = { { 255.8, 375.7, 274.5, 376.2 } },
    },
    -- 도서관 (2026-12-31 · 높이는 어림): 회랑에서 복도로 내려가는 계단
    [303] = {
        { 132, 138, 162, 168, 0.50, 0.50, x = 1 }, { 138, 144, 162, 168, 0.50, 0.50, x = 1 }, { 144, 150, 126, 132, 0.50, 0.50, x = 1 }, { 144, 150, 132, 138, 0.50, 0.50, x = 1 }, { 144, 150, 138, 144, 0.50, 0.50, x = 1 },
        { 144, 150, 144, 150, 0.50, 0.50, x = 1 }, { 144, 150, 150, 156, 0.50, 0.50, x = 1 }, { 144, 150, 156, 162, 0.50, 0.50, x = 1 }, { 150, 156, 120, 126, 0.50, 0.50, x = 1 }, { 150, 156, 126, 132, 0.50, 0.50, x = 1 },
        { 156, 162, 120, 126, 0.50, 0.50, x = 1 }, { 162, 168, 120, 126, 0.50, 0.50, x = 1 }, { 168, 174, 114, 120, 0.50, 0.50, x = 1 }, { 168, 174, 120, 126, 0.50, 0.50, x = 1 }, { 174, 180, 114, 120, 0.50, 0.50, x = 1 },
        { 180, 186, 114, 120, 0.50, 0.50, x = 1 }, { 186, 192, 114, 120, 0.50, 0.50, x = 1 }, { 186, 192, 120, 126, 0.50, 0.50, x = 1 }, { 192, 198, 120, 126, 0.50, 0.50, x = 1 }, { 198, 204, 120, 126, 0.50, 0.50, x = 1 },
        { 198, 204, 126, 132, 0.50, 0.50, x = 1 }, { 204, 210, 132, 138, 0.50, 0.50, x = 1 }, { 204, 210, 150, 156, 0.50, 0.50, x = 1 }, { 204, 210, 162, 168, 0.50, 0.50, x = 1 }, { 204, 210, 174, 180, 0.50, 0.50, x = 1 },
        { 204, 210, 186, 192, 0.50, 0.50, x = 1 }, { 204, 210, 198, 204, 0.50, 0.50, x = 1 }, { 204, 210, 216, 222, 0.50, 0.50, x = 1 }, { 204, 210, 228, 234, 0.50, 0.50, x = 1 }, { 204, 210, 240, 246, 0.50, 0.50, x = 1 },
        { 204, 210, 252, 258, 0.50, 0.50, x = 1 }, { 204, 210, 270, 276, 0.50, 0.50, x = 1 }, { 204, 210, 282, 288, 0.50, 0.50, x = 1 }, { 204, 210, 288, 294, 0.50, 0.50, x = 1 }, { 204, 210, 294, 300, 0.50, 0.50, x = 1 },
        { 204, 210, 300, 306, 0.50, 0.50, x = 1 }, { 204, 210, 306, 312, 0.50, 0.50, x = 1 }, { 204, 210, 312, 318, 0.50, 0.50, x = 1 }, { 204, 210, 318, 324, 0.50, 0.50, x = 1 }, { 210, 216, 318, 324, 0.50, 0.50, x = 1 },
        { 210, 216, 324, 330, 0.50, 0.50, x = 1 }, { 216, 222, 324, 330, 0.50, 0.50, x = 1 }, { 216, 222, 330, 336, 0.50, 0.50, x = 1 }, { 222, 228, 330, 336, 0.50, 0.50, x = 1 }, { 228, 234, 330, 336, 0.50, 0.50, x = 1 },
        { 234, 240, 330, 336, 0.50, 0.50, x = 1 }, { 240, 246, 330, 336, 0.50, 0.50, x = 1 }, { 246, 252, 330, 336, 0.50, 0.50, x = 1 }, { 246, 252, 336, 342, 0.50, 0.50, x = 1 }, { 252, 258, 336, 342, 0.50, 0.50, x = 1 },
        { 252, 258, 342, 348, 0.50, 0.50, x = 1 }, { 252, 258, 348, 354, 0.50, 0.50, x = 1 }, { 252, 258, 354, 360, 0.50, 0.50, x = 1 }, { 252, 258, 360, 366, 0.50, 0.50, x = 1 }, { 252, 258, 366, 372, 0.50, 0.50, x = 1 },
        { 252, 258, 372, 378, 0.50, 0.50, x = 1 }, { 252, 258, 378, 384, 0.50, 0.50, x = 1 }, { 252, 258, 384, 390, 0.50, 0.50, x = 1 }, { 252, 258, 396, 402, 0.50, 0.50, x = 1 }, { 252, 258, 402, 408, 0.50, 0.50, x = 1 },
        { 252, 258, 408, 414, 0.50, 0.50, x = 1 }, { 252, 258, 414, 420, 0.50, 0.50, x = 1 }, { 252, 258, 420, 426, 0.50, 0.50, x = 1 }, { 252, 258, 426, 432, 0.50, 0.50, x = 1 }, { 258, 264, 432, 438, 0.50, 0.50, x = 1 },
        { 258, 264, 438, 444, 0.50, 0.50, x = 1 }, { 258, 264, 444, 450, 0.50, 0.50, x = 1 }, { 258, 264, 450, 456, 0.50, 0.50, x = 1 }, { 258, 264, 456, 462, 0.50, 0.50, x = 1 }, { 258, 264, 462, 468, 0.50, 0.50, x = 1 },
        { 264, 270, 462, 468, 0.50, 0.50, x = 1 }, { 270, 276, 462, 468, 0.50, 0.50, x = 1 }, { 276, 282, 462, 468, 0.50, 0.50, x = 1 }, { 282, 288, 462, 468, 0.50, 0.50, x = 1 }, { 282, 288, 468, 474, 0.50, 0.50, x = 1 },
        { 288, 294, 468, 474, 0.50, 0.50, x = 1 }, { 288, 294, 558, 564, 0.50, 0.50, x = 1 }, { 294, 300, 468, 474, 0.50, 0.50, x = 1 }, { 294, 300, 546, 552, 0.50, 0.50, x = 1 }, { 294, 300, 552, 558, 0.50, 0.50, x = 1 },
        { 294, 300, 558, 564, 0.50, 0.50, x = 1 }, { 300, 306, 468, 474, 0.50, 0.50, x = 1 }, { 300, 306, 474, 480, 0.51, 0.50, x = 1 }, { 300, 306, 522, 528, 0.54, 0.50, x = 1 }, { 300, 306, 528, 534, 0.50, 0.50, x = 1 },
        { 300, 306, 534, 540, 0.50, 0.50, x = 1 }, { 300, 306, 540, 546, 0.50, 0.50, x = 1 }, { 306, 312, 468, 474, 0.50, 0.50, x = 1 }, { 306, 312, 474, 480, 0.50, 0.50, x = 1 }, { 306, 312, 480, 486, 0.50, 0.50, x = 1 },
        { 306, 312, 486, 492, 0.50, 0.50, x = 1 }, { 306, 312, 492, 498, 0.50, 0.50, x = 1 }, { 306, 312, 498, 504, 0.50, 0.50, x = 1 }, { 306, 312, 504, 510, 0.50, 0.50, x = 1 }, { 306, 312, 510, 516, 0.50, 0.50, x = 1 },
        { 306, 312, 516, 522, 0.50, 0.50, x = 1 }, { 306, 312, 522, 528, 0.50, 0.50, x = 1 }, { 306, 312, 528, 534, 0.50, 0.50, x = 1 }, { 312, 318, 468, 474, 0.50, 0.50, x = 1 }, { 318, 324, 468, 474, 0.50, 0.50, x = 1 },
        { 324, 330, 468, 474, 0.50, 0.50, x = 1 }, { 330, 336, 468, 474, 0.50, 0.50, x = 1 }, { 336, 342, 468, 474, 0.50, 0.50, x = 1 }, { 342, 348, 468, 474, 0.50, 0.50, x = 1 }, { 348, 354, 468, 474, 0.50, 0.50, x = 1 },
        { 354, 360, 468, 474, 0.50, 0.50, x = 1 }, { 360, 366, 462, 468, 0.50, 0.50, x = 1 }, { 366, 372, 462, 468, 0.50, 0.50, x = 1 }, { 372, 378, 462, 468, 0.50, 0.50, x = 1 }, { 378, 384, 450, 456, 0.50, 0.50, x = 1 },
        { 378, 384, 456, 462, 0.50, 0.50, x = 1 }, { 378, 384, 462, 468, 0.50, 0.52, x = 1 }, { 384, 390, 414, 420, 0.51, 0.50, x = 1 }, { 384, 390, 420, 426, 0.50, 0.50, x = 1 }, { 384, 390, 426, 432, 0.50, 0.50, x = 1 },
        { 384, 390, 432, 438, 0.50, 0.50, x = 1 }, { 384, 390, 438, 444, 0.50, 0.50, x = 1 }, { 384, 390, 444, 450, 0.50, 0.50, x = 1 }, { 384, 390, 450, 456, 0.50, 0.50, x = 1 }, { 390, 396, 414, 420, 0.50, 0.50, x = 1 },
        { 396, 402, 414, 420, 0.50, 0.50, x = 1 }, { 402, 408, 414, 420, 0.50, 0.50, x = 1 }, { 408, 414, 414, 420, 0.50, 0.40, x = 1 }, { 414, 420, 414, 420, 0.40, 0.23, x = 1 }, { 420, 426, 414, 420, 0.20, 0.10, x = 1 },
        { 426, 432, 414, 420, 0.07, 0.00, x = 1 },
        slope = true, up = { { 431.9, 414.8, 409.2, 415.2 } },
    },
    -- 가라앉은도시 (2026-12-31 · 높이는 어림): 모형 높이를 길이 지나는 칸마다 옮겨 적음
    [1029701] = {
        { 192, 204, 336, 348, 0.60, 0.60 }, { 204, 216, 336, 348, 0.60, 0.60 }, { 204, 216, 348, 360, 0.60, 0.60 }, { 216, 228, 348, 360, 0.60, 0.60 }, { 228, 240, 348, 360, 0.71, 0.60 }, { 228, 240, 360, 372, 0.60, 0.71 },
        { 240, 252, 360, 372, 0.60, 0.63 }, { 252, 264, 360, 372, 0.61, 0.73 }, { 264, 276, 360, 372, 0.62, 0.63 }, { 276, 288, 360, 372, 0.63, 0.84 }, { 288, 300, 360, 372, 0.65, 0.66 }, { 300, 312, 348, 360, 1.00, 0.65 },
        { 300, 312, 360, 372, 0.65, 0.65 }, { 312, 324, 348, 360, 0.65, 0.66 }, { 324, 336, 336, 348, 0.78, 0.65 }, { 324, 336, 348, 360, 0.65, 0.88 }, { 336, 348, 336, 348, 0.65, 0.65 }, { 348, 360, 336, 348, 0.66, 0.65 },
        { 360, 372, 336, 348, 0.79, 0.68 }, { 372, 384, 336, 348, 0.70, 0.70 }, { 384, 396, 336, 348, 0.70, 0.70 }, { 396, 408, 336, 348, 0.70, 0.70 }, { 408, 420, 336, 348, 0.70, 0.70 }, { 420, 432, 312, 324, 0.70, 0.70 },
        { 420, 432, 324, 336, 0.70, 0.70 }, { 420, 432, 336, 348, 0.70, 0.70 }, { 432, 444, 288, 300, 0.70, 0.70 }, { 432, 444, 300, 312, 0.70, 0.70 }, { 432, 444, 312, 324, 0.70, 0.70 }, { 432, 444, 324, 336, 0.70, 0.70 },
        { 432, 444, 336, 348, 0.70, 0.70 }, { 432, 444, 348, 360, 0.70, 0.70 }, { 432, 444, 360, 372, 0.70, 0.70 }, { 432, 444, 372, 384, 0.70, 0.70 }, { 444, 456, 288, 300, 0.70, 0.70 }, { 444, 456, 300, 312, 0.70, 0.70 },
        { 444, 456, 372, 384, 0.70, 0.70 }, { 444, 456, 384, 396, 0.70, 0.70 }, { 456, 468, 288, 300, 0.70, 0.70 }, { 456, 468, 384, 396, 0.70, 0.70 }, { 456, 468, 396, 408, 0.70, 0.70 }, { 468, 480, 288, 300, 0.71, 0.70 },
        { 468, 480, 396, 408, 0.70, 0.70 }, { 480, 492, 288, 300, 0.73, 0.70 }, { 480, 492, 396, 408, 0.70, 0.70 }, { 480, 492, 408, 420, 0.70, 0.70 }, { 492, 504, 276, 288, 0.76, 0.75 }, { 492, 504, 288, 300, 0.75, 0.70 },
        { 492, 504, 408, 420, 0.70, 0.70 }, { 504, 516, 264, 276, 0.76, 0.75 }, { 504, 516, 276, 288, 0.75, 0.76 }, { 504, 516, 408, 420, 0.70, 0.70 }, { 504, 516, 468, 480, 0.31, 0.51 }, { 516, 528, 252, 264, 0.79, 0.76 },
        { 516, 528, 264, 276, 0.76, 0.75 }, { 516, 528, 408, 420, 0.70, 0.70 }, { 516, 528, 468, 480, 0.31, 0.27 }, { 516, 528, 480, 492, 0.26, 0.17 }, { 528, 540, 240, 252, 0.90, 0.86 }, { 528, 540, 252, 264, 0.84, 0.79 },
        { 528, 540, 408, 420, 0.93, 0.70 }, { 528, 540, 480, 492, 0.44, 0.20 }, { 528, 540, 492, 504, 0.19, 0.15 }, { 540, 552, 240, 252, 0.90, 0.89 }, { 540, 552, 408, 420, 0.73, 0.70 }, { 540, 552, 480, 492, 0.22, 0.19 },
        { 540, 552, 492, 504, 0.19, 0.17 }, { 552, 564, 408, 420, 0.70, 0.70 }, { 552, 564, 420, 432, 0.70, 0.61 }, { 552, 564, 432, 444, 0.59, 0.48 }, { 552, 564, 444, 456, 0.45, 0.31 }, { 552, 564, 456, 468, 0.29, 0.21 },
        { 552, 564, 468, 480, 0.20, 0.17 }, { 552, 564, 480, 492, 0.16, 0.16 }, { 552, 564, 492, 504, 0.16, 0.16 }, { 564, 576, 468, 480, 0.18, 0.16 }, { 564, 576, 480, 492, 0.15, 0.16 }, { 564, 576, 492, 504, 0.16, 0.16 },
        { 564, 576, 504, 516, 0.15, 0.11 }, { 564, 576, 516, 528, 0.10, -0.19 }, { 576, 588, 456, 468, 0.23, 0.21 }, { 576, 588, 468, 480, 0.20, 0.45 }, { 576, 588, 516, 528, 0.03, -0.25 }, { 576, 588, 528, 540, -0.25, -0.25 },
        { 588, 600, 396, 408, -0.35, 0.70 }, { 588, 600, 408, 420, 0.70, 0.70 }, { 588, 600, 420, 432, 0.70, 0.70 }, { 588, 600, 432, 444, 0.70, 0.51 }, { 588, 600, 444, 456, 0.45, 0.24 }, { 588, 600, 456, 468, 0.20, 0.28 },
        { 588, 600, 528, 540, -0.25, -0.25 }, { 600, 612, 396, 408, 0.70, 0.70 }, { 600, 612, 408, 420, 0.70, 0.71 }, { 612, 624, 408, 420, 0.83, 0.72 }, { 624, 636, 408, 420, 1.14, 0.91 }, { 636, 648, 408, 420, 1.15, 1.15 },
        { 648, 660, 396, 408, 1.17, 1.15 }, { 660, 672, 360, 372, 1.41, 1.15 }, { 660, 672, 372, 384, 1.15, 1.15 }, { 660, 672, 384, 396, 1.15, 1.15 }, { 660, 672, 396, 408, 1.15, 1.15 }, { 672, 684, 360, 372, 1.40, 1.15 },
        { 684, 696, 360, 372, 1.42, 1.25 }, { 696, 708, 360, 372, 1.25, 1.25 }, { 708, 720, 336, 348, 1.25, 1.25 }, { 708, 720, 348, 360, 1.25, 1.25 }, { 720, 732, 312, 324, 1.50, 1.25 }, { 720, 732, 324, 336, 1.25, 1.25 },
        { 720, 732, 336, 348, 1.25, 1.44 }, { 732, 744, 312, 324, 1.25, 1.25 }, { 744, 756, 300, 312, 1.26, 1.25 }, { 756, 768, 300, 312, 1.25, 1.25 }, { 768, 780, 300, 312, 1.25, 1.25 }, { 780, 792, 300, 312, 1.28, 1.25 },
        { 792, 804, 312, 324, 1.25, 1.25 }, { 804, 816, 312, 324, 1.74, 1.25 }, { 804, 816, 324, 336, 1.25, 1.25 }, { 816, 828, 336, 348, 1.25, 1.25 }, { 828, 840, 336, 348, 1.71, 1.25 }, { 828, 840, 348, 360, 1.25, 1.25 },
        { 840, 852, 348, 360, 1.27, 1.25 }, { 852, 864, 348, 360, 1.74, 1.25 }, { 852, 864, 360, 372, 1.25, 1.67 },
        slope = true, up = { { 591.6, 460.8, 589.8, 433.2 }, { 614.1, 411.5, 632.0, 410.3 } },
    },
    [1029702] = {
        { 288, 300, 516, 528, 0.89, 0.89 }, { 300, 312, 504, 516, 0.79, 0.84 }, { 300, 312, 516, 528, 0.84, 0.85 }, { 312, 324, 504, 516, 0.57, 0.62 }, { 324, 336, 504, 516, 0.42, 0.43 }, { 336, 348, 504, 516, 0.39, 0.40 },
        { 348, 360, 504, 516, 0.36, 0.38 }, { 360, 372, 492, 504, -0.12, 0.17 }, { 360, 372, 504, 516, 0.19, 0.28 }, { 372, 384, 396, 408, -0.10, -0.20 }, { 372, 384, 408, 420, -0.20, -0.19 }, { 372, 384, 420, 432, -0.19, -0.10 },
        { 372, 384, 444, 456, 0.04, -0.07 }, { 372, 384, 456, 468, -0.01, 0.10 }, { 372, 384, 480, 492, -0.14, -0.14 }, { 372, 384, 492, 504, -0.14, -0.11 }, { 384, 396, 384, 396, -0.21, -0.22 }, { 384, 396, 396, 408, -0.22, -0.23 },
        { 384, 396, 456, 468, 0.07, 0.07 }, { 384, 396, 468, 480, 0.12, -0.10 }, { 384, 396, 480, 492, -0.13, -0.14 }, { 396, 408, 372, 384, -0.20, -0.22 }, { 396, 408, 384, 396, -0.22, -0.23 }, { 408, 420, 372, 384, -0.21, -0.12 },
        { 420, 432, 360, 372, -0.18, -0.20 }, { 420, 432, 372, 384, -0.21, -0.22 }, { 432, 444, 360, 372, 0.06, -0.11 }, { 444, 456, 360, 372, -0.17, 0.06 }, { 456, 468, 360, 372, 0.02, -0.16 }, { 468, 480, 348, 360, -0.14, 0.08 },
        { 468, 480, 360, 372, 0.09, -0.12 }, { 480, 492, 324, 336, 0.10, 0.10 }, { 480, 492, 336, 348, 0.10, 0.10 }, { 480, 492, 348, 360, 0.10, -0.15 }, { 492, 504, 312, 324, 0.10, 0.10 }, { 492, 504, 324, 336, 0.10, 0.10 },
        { 504, 516, 300, 312, 0.11, 0.10 }, { 516, 528, 288, 300, 0.14, 0.13 }, { 516, 528, 300, 312, 0.13, 0.12 }, { 528, 540, 288, 300, 0.15, 0.14 }, { 540, 552, 288, 300, 0.15, 0.15 }, { 552, 564, 288, 300, 0.15, 0.15 },
        { 564, 576, 288, 300, 0.15, 0.15 }, { 564, 576, 300, 312, 0.15, 0.15 }, { 576, 588, 216, 228, 0.30, 0.30 }, { 576, 588, 300, 312, 0.15, 0.15 }, { 576, 588, 312, 324, 0.15, 0.15 }, { 588, 600, 312, 324, 0.15, 0.15 },
        { 600, 612, 312, 324, 0.16, 0.15 }, { 600, 612, 324, 336, 0.14, 0.13 }, { 612, 624, 324, 336, 0.13, 0.11 }, { 624, 636, 336, 348, -0.13, -0.20 }, { 636, 648, 336, 348, -0.21, -0.21 }, { 636, 648, 348, 360, -0.18, 0.01 },
        { 648, 660, 348, 360, -0.01, -0.25 }, { 648, 660, 360, 372, -0.25, -0.25 }, { 660, 672, 360, 372, -0.25, -0.25 }, { 672, 684, 96, 108, 1.10, 1.09 }, { 672, 684, 372, 384, -0.25, -0.25 },
        slope = true, up = { { 347.7, 511.3, 312.6, 515.4 }, { 584.7, 221.2, 678.1, 100.4 } },
    },
    -- 크롤도크 (2026-12-31 · 높이는 어림): 입구에서 꼭대기 홀까지 계속 오르막
    [1030391] = {
        { 204, 210, 492, 498, 0.07, 0.07, x = 1 }, { 204, 210, 498, 504, 0.06, 0.06, x = 1 }, { 204, 210, 504, 510, 0.05, 0.04, x = 1 }, { 204, 210, 510, 516, 0.04, 0.03, x = 1 }, { 204, 210, 516, 522, 0.02, 0.02, x = 1 },
        { 204, 210, 522, 528, 0.02, 0.02, x = 1 }, { 210, 216, 486, 492, 0.09, 0.08, x = 1 }, { 210, 216, 492, 498, 0.07, 0.07, x = 1 }, { 216, 222, 480, 486, 0.10, 0.09, x = 1 }, { 216, 222, 486, 492, 0.08, 0.08, x = 1 },
        { 222, 228, 486, 492, 0.08, 0.07, x = 1 }, { 228, 234, 492, 498, 0.05, 0.05, x = 1 }, { 234, 240, 492, 498, 0.05, 0.05, x = 1 }, { 234, 240, 498, 504, 0.03, 0.03, x = 1 }, { 240, 246, 498, 504, 0.03, 0.03, x = 1 },
        { 246, 252, 498, 504, 0.03, 0.04, x = 1 }, { 246, 252, 504, 510, 0.02, 0.02, x = 1 }, { 252, 258, 444, 450, 0.14, 0.14, x = 1 }, { 252, 258, 450, 456, 0.12, 0.12, x = 1 }, { 252, 258, 498, 504, 0.04, 0.04, x = 1 },
        { 258, 264, 432, 438, 0.20, 0.20, x = 1 }, { 258, 264, 438, 444, 0.17, 0.18, x = 1 }, { 258, 264, 444, 450, 0.14, 0.15, x = 1 }, { 258, 264, 450, 456, 0.12, 0.12, x = 1 }, { 258, 264, 456, 462, 0.11, 0.11, x = 1 },
        { 258, 264, 498, 504, 0.04, 0.05, x = 1 }, { 264, 270, 420, 426, 0.24, 0.24, x = 1 }, { 264, 270, 426, 432, 0.23, 0.23, x = 1 }, { 264, 270, 432, 438, 0.20, 0.21, x = 1 }, { 264, 270, 456, 462, 0.11, 0.12, x = 1 },
        { 264, 270, 498, 504, 0.05, 0.05, x = 1 }, { 270, 276, 414, 420, 0.25, 0.25, x = 1 }, { 270, 276, 420, 426, 0.24, 0.24, x = 1 }, { 270, 276, 456, 462, 0.12, 0.12, x = 1 }, { 270, 276, 498, 504, 0.05, 0.05, x = 1 },
        { 276, 282, 408, 414, 0.26, 0.26, x = 1 }, { 276, 282, 414, 420, 0.25, 0.25, x = 1 }, { 276, 282, 456, 462, 0.12, 0.12, x = 1 }, { 276, 282, 498, 504, 0.05, 0.04, x = 1 }, { 282, 288, 408, 414, 0.26, 0.28, x = 1 },
        { 282, 288, 456, 462, 0.12, 0.11, x = 1 }, { 282, 288, 462, 468, 0.11, 0.11, x = 1 }, { 282, 288, 492, 498, 0.04, 0.03, x = 1 }, { 282, 288, 498, 504, 0.04, 0.03, x = 1 }, { 288, 294, 408, 414, 0.28, 0.30, x = 1 },
        { 288, 294, 462, 468, 0.11, 0.10, x = 1 }, { 288, 294, 492, 498, 0.03, 0.03, x = 1 }, { 294, 300, 408, 414, 0.30, 0.33, x = 1 }, { 294, 300, 462, 468, 0.10, 0.10, x = 1 }, { 294, 300, 486, 492, 0.05, 0.05, x = 1 },
        { 294, 300, 492, 498, 0.03, 0.03, x = 1 }, { 300, 306, 402, 408, 0.35, 0.38, x = 1 }, { 300, 306, 408, 414, 0.33, 0.35, x = 1 }, { 300, 306, 462, 468, 0.10, 0.11, x = 1 }, { 300, 306, 468, 474, 0.10, 0.11, x = 1 },
        { 300, 306, 474, 480, 0.09, 0.10, x = 1 }, { 300, 306, 480, 486, 0.08, 0.09, x = 1 }, { 300, 306, 486, 492, 0.05, 0.07, x = 1 }, { 300, 306, 492, 498, 0.03, 0.05, x = 1 }, { 306, 312, 402, 408, 0.38, 0.40, x = 1 },
        { 312, 318, 402, 408, 0.40, 0.41, x = 1 }, { 318, 324, 396, 402, 0.42, 0.43, x = 1 }, { 318, 324, 402, 408, 0.41, 0.42, x = 1 }, { 324, 330, 396, 402, 0.43, 0.45, x = 1 }, { 324, 330, 402, 408, 0.42, 0.43, x = 1 },
        { 330, 336, 402, 408, 0.44, 0.47, x = 1 }, { 336, 342, 402, 408, 0.48, 0.53, x = 1 }, { 336, 342, 408, 414, 0.47, 0.51, x = 1 }, { 342, 348, 408, 414, 0.52, 0.57, x = 1 }, { 342, 348, 414, 420, 0.50, 0.54, x = 1 },
        { 348, 354, 414, 420, 0.55, 0.58, x = 1 }, { 354, 360, 414, 420, 0.59, 0.61, x = 1 }, { 354, 360, 420, 426, 0.55, 0.56, x = 1 }, { 360, 366, 420, 426, 0.56, 0.56, x = 1 }, { 366, 372, 420, 426, 0.56, 0.56, x = 1 },
        { 366, 372, 426, 432, 0.53, 0.53, x = 1 }, { 372, 378, 378, 384, 1.16, 0.95, x = 1 }, { 372, 378, 426, 432, 0.53, 0.54, x = 1 }, { 372, 378, 432, 438, 0.52, 0.53, x = 1 }, { 378, 384, 372, 378, 0.94, 0.94, x = 1 },
        { 378, 384, 378, 384, 0.95, 0.94, x = 1 }, { 378, 384, 432, 438, 0.53, 0.54, x = 1 }, { 378, 384, 438, 444, 0.52, 0.53, x = 1 }, { 378, 384, 444, 450, 0.52, 0.53, x = 1 }, { 384, 390, 366, 372, 0.93, 0.93, x = 1 },
        { 384, 390, 372, 378, 0.94, 0.93, x = 1 }, { 384, 390, 444, 450, 0.53, 0.54, x = 1 }, { 384, 390, 450, 456, 0.53, 0.53, x = 1 }, { 384, 390, 456, 462, 0.52, 0.52, x = 1 }, { 390, 396, 360, 366, 0.91, 0.90, x = 1 },
        { 390, 396, 366, 372, 0.92, 0.91, x = 1 }, { 390, 396, 456, 462, 0.53, 0.53, x = 1 }, { 390, 396, 462, 468, 0.51, 0.52, x = 1 }, { 396, 402, 348, 354, 0.88, 0.87, x = 1 }, { 396, 402, 354, 360, 0.89, 0.88, x = 1 },
        { 396, 402, 360, 366, 0.90, 0.89, x = 1 }, { 396, 402, 462, 468, 0.52, 0.52, x = 1 }, { 396, 402, 468, 474, 0.51, 0.51, x = 1 }, { 402, 408, 336, 342, 0.86, 0.86, x = 1 }, { 402, 408, 342, 348, 0.87, 0.86, x = 1 },
        { 402, 408, 348, 354, 0.87, 0.86, x = 1 }, { 402, 408, 354, 360, 0.88, 0.87, x = 1 }, { 402, 408, 360, 366, 0.88, 0.87, x = 1 }, { 402, 408, 468, 474, 0.51, 0.51, x = 1 }, { 402, 408, 474, 480, 0.50, 0.51, x = 1 },
        { 408, 414, 330, 336, 0.86, 0.85, x = 1 }, { 408, 414, 336, 342, 0.86, 0.85, x = 1 }, { 408, 414, 360, 366, 0.87, 0.86, x = 1 }, { 408, 414, 474, 480, 0.51, 0.51, x = 1 }, { 408, 414, 480, 486, 0.50, 0.50, x = 1 },
        { 414, 420, 324, 330, 0.85, 0.85, x = 1 }, { 414, 420, 330, 336, 0.85, 0.85, x = 1 }, { 414, 420, 360, 366, 0.86, 0.85, x = 1 }, { 414, 420, 366, 372, 0.86, 0.85, x = 1 }, { 414, 420, 474, 480, 0.51, 0.51, x = 1 },
        { 414, 420, 480, 486, 0.50, 0.51, x = 1 }, { 414, 420, 486, 492, 0.50, 0.51, x = 1 }, { 420, 426, 324, 330, 0.85, 0.85, x = 1 }, { 420, 426, 330, 336, 0.85, 0.85, x = 1 }, { 420, 426, 366, 372, 0.85, 0.85, x = 1 },
        { 420, 426, 480, 486, 0.51, 0.51, x = 1 }, { 420, 426, 486, 492, 0.51, 0.51, x = 1 }, { 426, 432, 324, 330, 0.85, 0.85, x = 1 }, { 426, 432, 330, 336, 0.85, 0.85, x = 1 }, { 426, 432, 366, 372, 0.85, 0.85, x = 1 },
        { 426, 432, 486, 492, 0.52, 0.53, x = 1 }, { 426, 432, 492, 498, 0.52, 0.53, x = 1 }, { 432, 438, 330, 336, 0.85, 0.85, x = 1 }, { 432, 438, 366, 372, 0.85, 0.85, x = 1 }, { 432, 438, 492, 498, 0.53, 0.54, x = 1 },
        { 438, 444, 330, 336, 0.85, 0.85, x = 1 }, { 438, 444, 336, 342, 0.85, 0.85, x = 1 }, { 438, 444, 366, 372, 0.85, 0.85, x = 1 }, { 438, 444, 498, 504, 0.55, 0.55, x = 1 }, { 444, 450, 336, 342, 0.85, 0.85, x = 1 },
        { 444, 450, 366, 372, 0.85, 0.85, x = 1 }, { 444, 450, 498, 504, 0.55, 0.56, x = 1 }, { 450, 456, 336, 342, 0.85, 0.85, x = 1 }, { 450, 456, 366, 372, 0.85, 0.85, x = 1 }, { 450, 456, 498, 504, 0.56, 0.56, x = 1 },
        { 456, 462, 336, 342, 0.85, 0.85, x = 1 }, { 456, 462, 366, 372, 0.85, 0.85, x = 1 }, { 456, 462, 498, 504, 0.56, 0.57, x = 1 }, { 456, 462, 504, 510, 0.57, 0.56, x = 1 }, { 462, 468, 336, 342, 0.85, 0.85, x = 1 },
        { 462, 468, 366, 372, 0.85, 0.85, x = 1 }, { 462, 468, 504, 510, 0.56, 0.57, x = 1 }, { 462, 468, 510, 516, 0.77, 0.57, x = 1 }, { 468, 474, 336, 342, 0.85, 0.85, x = 1 }, { 468, 474, 366, 372, 0.85, 0.85, x = 1 },
        { 468, 474, 372, 378, 0.85, 0.85, x = 1 }, { 468, 474, 504, 510, 0.57, 0.58, x = 1 }, { 468, 474, 510, 516, 0.57, 0.58, x = 1 }, { 474, 480, 336, 342, 0.85, 0.85, x = 1 }, { 474, 480, 372, 378, 0.85, 0.85, x = 1 },
        { 474, 480, 378, 384, 0.85, 0.85, x = 1 }, { 474, 480, 504, 510, 0.58, 0.59, x = 1 }, { 480, 486, 336, 342, 0.85, 0.85, x = 1 }, { 480, 486, 378, 384, 0.85, 0.85, x = 1 }, { 480, 486, 504, 510, 0.59, 0.60, x = 1 },
        { 486, 492, 336, 342, 0.85, 0.85, x = 1 }, { 486, 492, 378, 384, 0.85, 0.85, x = 1 }, { 486, 492, 384, 390, 0.84, 0.85, x = 1 }, { 486, 492, 504, 510, 0.60, 0.61, x = 1 }, { 492, 498, 336, 342, 0.85, 0.85, x = 1 },
        { 492, 498, 384, 390, 0.85, 0.85, x = 1 }, { 492, 498, 504, 510, 0.61, 0.61, x = 1 }, { 498, 504, 336, 342, 0.85, 0.86, x = 1 }, { 498, 504, 378, 384, 0.85, 0.85, x = 1 }, { 498, 504, 504, 510, 0.61, 0.61, x = 1 },
        { 504, 510, 336, 342, 0.86, 0.86, x = 1 }, { 504, 510, 372, 378, 0.86, 0.86, x = 1 }, { 504, 510, 378, 384, 0.85, 0.86, x = 1 }, { 504, 510, 498, 504, 0.62, 0.63, x = 1 }, { 504, 510, 504, 510, 0.61, 0.62, x = 1 },
        { 510, 516, 330, 336, 0.86, 0.87, x = 1 }, { 510, 516, 336, 342, 0.86, 0.87, x = 1 }, { 510, 516, 366, 372, 0.86, 0.87, x = 1 }, { 510, 516, 372, 378, 0.86, 0.86, x = 1 }, { 510, 516, 492, 498, 0.64, 0.65, x = 1 },
        { 510, 516, 498, 504, 0.63, 0.64, x = 1 }, { 516, 522, 336, 342, 0.87, 0.87, x = 1 }, { 516, 522, 366, 372, 0.87, 1.01, x = 1 }, { 516, 522, 480, 486, 0.69, 0.69, x = 1 }, { 516, 522, 486, 492, 0.67, 0.69, x = 1 },
        { 516, 522, 492, 498, 0.66, 0.67, x = 1 }, { 522, 528, 330, 336, 0.87, 0.87, x = 1 }, { 522, 528, 336, 342, 0.87, 0.87, x = 1 }, { 522, 528, 366, 372, 1.27, 1.30, x = 1 }, { 522, 528, 474, 480, 0.70, 0.70, x = 1 },
        { 522, 528, 480, 486, 0.69, 0.70, x = 1 }, { 528, 534, 312, 318, 0.87, 0.87, x = 1 }, { 528, 534, 318, 324, 0.87, 0.87, x = 1 }, { 528, 534, 324, 330, 0.87, 0.87, x = 1 }, { 528, 534, 360, 366, 1.30, 1.30, x = 1 },
        { 528, 534, 468, 474, 0.71, 0.71, x = 1 }, { 528, 534, 474, 480, 0.70, 0.70, x = 1 }, { 528, 534, 480, 486, 0.70, 0.70, x = 1 }, { 534, 540, 312, 318, 0.87, 0.87, x = 1 }, { 534, 540, 318, 324, 0.87, 0.86, x = 1 },
        { 534, 540, 360, 366, 1.30, 1.30, x = 1 }, { 534, 540, 462, 468, 0.71, 0.72, x = 1 }, { 540, 546, 306, 312, 0.88, 0.88, x = 1 }, { 540, 546, 312, 318, 0.87, 0.87, x = 1 }, { 540, 546, 354, 360, 1.30, 1.30, x = 1 },
        { 540, 546, 456, 462, 0.73, 0.74, x = 1 }, { 546, 552, 306, 312, 0.88, 0.88, x = 1 }, { 546, 552, 312, 318, 0.87, 0.87, x = 1 }, { 546, 552, 318, 324, 0.86, 0.87, x = 1 }, { 546, 552, 324, 330, 0.86, 0.87, x = 1 },
        { 546, 552, 348, 354, 1.30, 1.30, x = 1 }, { 546, 552, 354, 360, 1.30, 1.30, x = 1 }, { 546, 552, 444, 450, 0.79, 0.80, x = 1 }, { 546, 552, 450, 456, 0.76, 0.78, x = 1 }, { 552, 558, 312, 318, 0.87, 0.89, x = 1 },
        { 552, 558, 318, 324, 0.87, 0.90, x = 1 }, { 552, 558, 330, 336, 1.16, 1.30, x = 1 }, { 552, 558, 336, 342, 1.30, 1.30, x = 1 }, { 552, 558, 348, 354, 1.30, 1.30, x = 1 }, { 552, 558, 432, 438, 0.83, 0.84, x = 1 },
        { 552, 558, 438, 444, 0.82, 0.83, x = 1 }, { 552, 558, 444, 450, 0.80, 0.81, x = 1 }, { 558, 564, 336, 342, 1.30, 1.30, x = 1 }, { 558, 564, 342, 348, 1.30, 1.30, x = 1 }, { 558, 564, 348, 354, 1.30, 1.30, x = 1 },
        { 558, 564, 420, 426, 0.85, 0.85, x = 1 }, { 558, 564, 426, 432, 0.85, 0.85, x = 1 }, { 564, 570, 336, 342, 1.30, 1.30, x = 1 }, { 564, 570, 342, 348, 1.30, 1.30, x = 1 }, { 564, 570, 408, 414, 0.86, 0.87, x = 1 },
        { 564, 570, 414, 420, 0.86, 0.86, x = 1 }, { 564, 570, 420, 426, 0.85, 0.85, x = 1 }, { 570, 576, 330, 336, 1.30, 1.30, x = 1 }, { 570, 576, 336, 342, 1.30, 1.30, x = 1 }, { 570, 576, 396, 402, 0.89, 0.90, x = 1 },
        { 570, 576, 402, 408, 0.88, 0.89, x = 1 }, { 570, 576, 408, 414, 0.87, 0.87, x = 1 }, { 576, 582, 324, 330, 1.30, 1.30, x = 1 }, { 576, 582, 330, 336, 1.30, 1.30, x = 1 }, { 576, 582, 396, 402, 0.91, 0.92, x = 1 },
        { 582, 588, 318, 324, 1.30, 1.30, x = 1 }, { 582, 588, 324, 330, 1.30, 1.30, x = 1 }, { 582, 588, 390, 396, 0.93, 0.94, x = 1 }, { 588, 594, 312, 318, 1.30, 1.30, x = 1 }, { 588, 594, 318, 324, 1.30, 1.30, x = 1 },
        { 588, 594, 384, 390, 0.95, 0.95, x = 1 }, { 588, 594, 390, 396, 0.94, 0.94, x = 1 }, { 594, 600, 312, 318, 1.30, 1.30, x = 1 }, { 594, 600, 390, 396, 0.94, 0.95, x = 1 }, { 600, 606, 306, 312, 1.30, 1.30, x = 1 },
        { 600, 606, 390, 396, 0.95, 0.95, x = 1 }, { 600, 606, 396, 402, 0.94, 0.94, x = 1 }, { 606, 612, 294, 300, 1.30, 1.30, x = 1 }, { 606, 612, 300, 306, 1.30, 1.30, x = 1 }, { 606, 612, 306, 312, 1.30, 1.30, x = 1 },
        { 606, 612, 390, 396, 0.95, 0.96, x = 1 }, { 606, 612, 396, 402, 0.94, 0.95, x = 1 }, { 612, 618, 282, 288, 1.29, 1.30, x = 1 }, { 612, 618, 288, 294, 1.29, 1.29, x = 1 }, { 612, 618, 294, 300, 1.30, 1.28, x = 1 },
        { 612, 618, 300, 306, 1.30, 1.30, x = 1 }, { 612, 618, 306, 312, 1.30, 1.22, x = 1 }, { 612, 618, 378, 384, 0.97, 0.98, x = 1 }, { 612, 618, 384, 390, 0.96, 0.97, x = 1 }, { 612, 618, 390, 396, 0.96, 0.96, x = 1 },
        { 618, 624, 270, 276, 1.36, 1.38, x = 1 }, { 618, 624, 276, 282, 1.33, 1.34, x = 1 }, { 618, 624, 306, 312, 1.22, 1.21, x = 1 }, { 618, 624, 312, 318, 1.17, 1.15, x = 1 }, { 618, 624, 318, 324, 1.12, 1.11, x = 1 },
        { 618, 624, 324, 330, 1.07, 1.07, x = 1 }, { 618, 624, 330, 336, 1.04, 1.04, x = 1 }, { 618, 624, 336, 342, 1.01, 1.02, x = 1 }, { 618, 624, 378, 384, 0.98, 0.98, x = 1 }, { 624, 630, 264, 270, 1.41, 1.42, x = 1 },
        { 624, 630, 270, 276, 1.38, 1.40, x = 1 }, { 624, 630, 336, 342, 1.02, 1.03, x = 1 }, { 624, 630, 372, 378, 0.99, 1.00, x = 1 }, { 624, 630, 378, 384, 0.99, 0.99, x = 1 }, { 630, 636, 258, 264, 1.79, 1.44, x = 1 },
        { 630, 636, 264, 270, 1.42, 1.43, x = 1 }, { 630, 636, 342, 348, 1.02, 1.03, x = 1 }, { 630, 636, 360, 366, 1.00, 1.00, x = 1 }, { 630, 636, 366, 372, 1.00, 1.00, x = 1 }, { 630, 636, 372, 378, 1.00, 1.00, x = 1 },
        { 630, 636, 378, 384, 0.99, 1.00, x = 1 }, { 636, 642, 258, 264, 1.43, 1.43, x = 1 }, { 636, 642, 264, 270, 1.43, 1.43, x = 1 }, { 636, 642, 342, 348, 1.03, 1.04, x = 1 }, { 636, 642, 348, 354, 1.02, 1.02, x = 1 },
        { 636, 642, 360, 366, 1.00, 1.01, x = 1 }, { 636, 642, 372, 378, 1.00, 1.00, x = 1 }, { 642, 648, 252, 258, 1.44, 1.45, x = 1 }, { 642, 648, 258, 264, 1.43, 1.43, x = 1 }, { 642, 648, 348, 354, 1.03, 1.03, x = 1 },
        { 642, 648, 360, 366, 1.01, 1.01, x = 1 }, { 642, 648, 372, 378, 1.00, 1.00, x = 1 }, { 648, 654, 240, 246, 1.50, 1.52, x = 1 }, { 648, 654, 246, 252, 1.47, 1.48, x = 1 }, { 648, 654, 252, 258, 1.45, 1.45, x = 1 },
        { 648, 654, 348, 354, 1.03, 1.04, x = 1 }, { 648, 654, 366, 372, 1.01, 1.01, x = 1 }, { 648, 654, 372, 378, 1.01, 1.01, x = 1 }, { 654, 660, 240, 246, 1.52, 1.54, x = 1 }, { 654, 660, 348, 354, 1.04, 1.05, x = 1 },
        { 654, 660, 360, 366, 1.02, 1.03, x = 1 }, { 654, 660, 366, 372, 1.02, 1.02, x = 1 }, { 660, 666, 228, 234, 1.61, 1.61, x = 1 }, { 660, 666, 234, 240, 1.58, 1.59, x = 1 }, { 660, 666, 348, 354, 1.05, 1.06, x = 1 },
        { 660, 666, 354, 360, 1.04, 1.05, x = 1 }, { 660, 666, 360, 366, 1.03, 1.04, x = 1 }, { 666, 672, 120, 126, 1.96, 1.92, x = 1 }, { 666, 672, 126, 132, 1.99, 1.90, x = 1 }, { 666, 672, 210, 216, 1.64, 1.64, x = 1 },
        { 666, 672, 216, 222, 1.63, 1.63, x = 1 }, { 666, 672, 222, 228, 1.63, 1.63, x = 1 }, { 666, 672, 228, 234, 1.62, 1.61, x = 1 }, { 666, 672, 342, 348, 1.07, 1.08, x = 1 }, { 666, 672, 348, 354, 1.06, 1.07, x = 1 },
        { 666, 672, 354, 360, 1.05, 1.06, x = 1 }, { 672, 678, 102, 108, 2.03, 2.01, x = 1 }, { 672, 678, 108, 114, 1.98, 1.98, x = 1 }, { 672, 678, 114, 120, 1.95, 2.03, x = 1 }, { 672, 678, 126, 132, 1.90, 1.90, x = 1 },
        { 672, 678, 132, 138, 1.89, 1.89, x = 1 }, { 672, 678, 174, 180, 1.75, 1.75, x = 1 }, { 672, 678, 180, 186, 1.74, 1.74, x = 1 }, { 672, 678, 186, 192, 1.73, 1.73, x = 1 }, { 672, 678, 192, 198, 1.70, 1.70, x = 1 },
        { 672, 678, 198, 204, 1.67, 1.67, x = 1 }, { 672, 678, 204, 210, 1.65, 1.64, x = 1 }, { 672, 678, 210, 216, 1.64, 1.63, x = 1 }, { 672, 678, 330, 336, 1.10, 1.10, x = 1 }, { 672, 678, 336, 342, 1.09, 1.10, x = 1 },
        { 672, 678, 342, 348, 1.08, 1.09, x = 1 }, { 678, 684, 96, 102, 2.03, 2.04, x = 1 }, { 678, 684, 102, 108, 2.01, 2.06, x = 1 }, { 678, 684, 132, 138, 1.89, 1.89, x = 1 }, { 678, 684, 138, 144, 1.89, 1.89, x = 1 },
        { 678, 684, 144, 150, 1.88, 1.88, x = 1 }, { 678, 684, 150, 156, 1.86, 1.86, x = 1 }, { 678, 684, 156, 162, 1.83, 1.84, x = 1 }, { 678, 684, 162, 168, 1.79, 1.80, x = 1 }, { 678, 684, 168, 174, 1.77, 1.77, x = 1 },
        { 678, 684, 174, 180, 1.75, 1.75, x = 1 }, { 678, 684, 180, 186, 1.74, 1.74, x = 1 }, { 678, 684, 324, 330, 1.10, 1.10, x = 1 }, { 678, 684, 330, 336, 1.10, 1.10, x = 1 }, { 684, 690, 132, 138, 1.89, 2.63, x = 1 },
        slope = true, up = { { 533.1, 481.9, 553.7, 448.6 }, { 573.5, 407.9, 588.1, 392.3 }, { 634.4, 261.9, 651.4, 243.3 }, { 675.0, 176.3, 679.3, 151.1 } },
    },
    -- 무기고 (2026-12-31 · 높이는 어림): 평평해요
    [304] = {
        { 630, 636, 588, 594, 0.04, 0.00, x = 1 },
        slope = true, up = {  },
    },
    -- 가시덩굴구릉 (2026-12-31 · 높이는 어림): 소용돌이가 안쪽으로 갈수록 높아요
    [300] = {
        { 288, 296, 120, 128, 0.02, 0.02, x = 1 }, { 296, 304, 120, 128, 0.02, 0.02, x = 1 }, { 304, 312, 120, 128, 0.02, 0.02, x = 1 }, { 312, 320, 120, 128, 0.02, 0.03, x = 1 }, { 320, 328, 120, 128, 0.03, 0.03, x = 1 },
        { 328, 336, 120, 128, 0.03, 0.03, x = 1 }, { 328, 336, 128, 136, 0.11, 0.03, x = 1 }, { 328, 336, 352, 360, 0.93, 0.92, x = 1 }, { 328, 336, 360, 368, 0.95, 0.94, x = 1 }, { 328, 336, 368, 376, 0.96, 0.97, x = 1 },
        { 328, 336, 376, 384, 0.98, 0.98, x = 1 }, { 328, 336, 384, 392, 1.00, 0.99, x = 1 }, { 328, 336, 392, 400, 1.09, 1.01, x = 1 }, { 336, 344, 128, 136, 0.03, 0.04, x = 1 }, { 336, 344, 344, 352, 0.91, 0.90, x = 1 },
        { 336, 344, 352, 360, 0.92, 0.92, x = 1 }, { 336, 344, 400, 408, 1.02, 1.03, x = 1 }, { 336, 344, 408, 416, 1.03, 1.04, x = 1 }, { 336, 344, 416, 424, 1.05, 1.05, x = 1 }, { 336, 344, 424, 432, 1.06, 1.07, x = 1 },
        { 344, 352, 128, 136, 0.04, 0.04, x = 1 }, { 344, 352, 136, 144, 0.07, 0.04, x = 1 }, { 344, 352, 336, 344, 0.89, 0.88, x = 1 }, { 344, 352, 344, 352, 0.90, 0.89, x = 1 }, { 344, 352, 424, 432, 1.07, 1.13, x = 1 },
        { 344, 352, 432, 440, 1.08, 1.25, x = 1 }, { 344, 352, 440, 448, 1.09, 1.12, x = 1 }, { 344, 352, 448, 456, 1.11, 1.12, x = 1 }, { 352, 360, 136, 144, 0.04, 0.10, x = 1 }, { 352, 360, 144, 152, 0.08, 0.04, x = 1 },
        { 352, 360, 328, 336, 0.87, 0.86, x = 1 }, { 352, 360, 336, 344, 0.88, 0.87, x = 1 }, { 352, 360, 456, 464, 1.13, 1.14, x = 1 }, { 352, 360, 464, 472, 1.39, 1.16, x = 1 }, { 360, 368, 144, 152, 0.04, 0.08, x = 1 },
        { 360, 368, 152, 160, 0.05, 0.05, x = 1 }, { 360, 368, 320, 328, 0.85, 0.84, x = 1 }, { 360, 368, 328, 336, 0.86, 0.85, x = 1 }, { 360, 368, 464, 472, 1.16, 1.21, x = 1 }, { 360, 368, 472, 480, 1.20, 1.18, x = 1 },
        { 368, 376, 152, 160, 0.05, 0.05, x = 1 }, { 368, 376, 320, 328, 0.84, 0.83, x = 1 }, { 368, 376, 472, 480, 1.18, 1.19, x = 1 }, { 368, 376, 480, 488, 1.20, 1.21, x = 1 }, { 376, 384, 152, 160, 0.05, 0.06, x = 1 },
        { 376, 384, 312, 320, 0.82, 0.81, x = 1 }, { 376, 384, 320, 328, 0.83, 1.07, x = 1 }, { 376, 384, 480, 488, 1.21, 1.22, x = 1 }, { 376, 384, 488, 496, 1.22, 1.23, x = 1 }, { 384, 392, 144, 152, 0.06, 0.07, x = 1 },
        { 384, 392, 304, 312, 0.80, 0.79, x = 1 }, { 384, 392, 312, 320, 0.81, 0.80, x = 1 }, { 384, 392, 488, 496, 1.23, 1.25, x = 1 }, { 384, 392, 496, 504, 1.25, 1.26, x = 1 }, { 392, 400, 136, 144, 0.07, 0.08, x = 1 },
        { 392, 400, 144, 152, 0.07, 0.07, x = 1 }, { 392, 400, 304, 312, 0.79, 0.78, x = 1 }, { 392, 400, 496, 504, 1.26, 1.27, x = 1 }, { 400, 408, 128, 136, 0.09, 0.09, x = 1 }, { 400, 408, 136, 144, 0.08, 0.08, x = 1 },
        { 400, 408, 304, 312, 0.78, 0.77, x = 1 }, { 400, 408, 360, 368, 2.12, 2.12, x = 1 }, { 400, 408, 368, 376, 2.14, 2.14, x = 1 }, { 400, 408, 376, 384, 2.16, 2.16, x = 1 }, { 400, 408, 384, 392, 2.18, 2.18, x = 1 },
        { 400, 408, 392, 400, 2.20, 2.22, x = 1 }, { 400, 408, 496, 504, 1.28, 1.29, x = 1 }, { 400, 408, 504, 512, 1.28, 1.30, x = 1 }, { 408, 416, 120, 128, 0.09, 0.10, x = 1 }, { 408, 416, 128, 136, 0.09, 0.09, x = 1 },
        { 408, 416, 296, 304, 0.76, 0.75, x = 1 }, { 408, 416, 304, 312, 0.76, 0.82, x = 1 }, { 408, 416, 360, 368, 2.12, 2.10, x = 1 }, { 408, 416, 392, 400, 2.23, 2.25, x = 1 }, { 408, 416, 400, 408, 2.25, 2.25, x = 1 },
        { 408, 416, 504, 512, 1.30, 1.31, x = 1 }, { 416, 424, 120, 128, 0.10, 0.10, x = 1 }, { 416, 424, 296, 304, 0.75, 0.73, x = 1 }, { 416, 424, 352, 360, 2.09, 2.07, x = 1 }, { 416, 424, 360, 368, 2.09, 2.09, x = 1 },
        { 416, 424, 392, 400, 2.26, 2.28, x = 1 }, { 416, 424, 400, 408, 2.26, 2.28, x = 1 }, { 416, 424, 504, 512, 1.31, 1.33, x = 1 }, { 424, 432, 120, 128, 0.10, 0.11, x = 1 }, { 424, 432, 184, 192, 0.18, 0.17, x = 1 },
        { 424, 432, 192, 200, 0.18, 0.18, x = 1 }, { 424, 432, 200, 208, 0.26, 0.18, x = 1 }, { 424, 432, 296, 304, 0.73, 0.72, x = 1 }, { 424, 432, 352, 360, 2.07, 2.05, x = 1 }, { 424, 432, 400, 408, 2.28, 2.31, x = 1 },
        { 424, 432, 504, 512, 1.33, 1.34, x = 1 }, { 432, 440, 120, 128, 0.11, 0.12, x = 1 }, { 432, 440, 176, 184, 0.17, 0.17, x = 1 }, { 432, 440, 184, 192, 0.17, 0.46, x = 1 }, { 432, 440, 200, 208, 0.18, 0.18, x = 1 },
        { 432, 440, 296, 304, 0.72, 0.71, x = 1 }, { 432, 440, 344, 352, 2.03, 2.01, x = 1 }, { 432, 440, 352, 360, 2.05, 2.03, x = 1 }, { 432, 440, 400, 408, 2.31, 2.33, x = 1 }, { 432, 440, 504, 512, 1.34, 1.36, x = 1 },
        { 440, 448, 120, 128, 0.12, 0.12, x = 1 }, { 440, 448, 168, 176, 0.17, 0.17, x = 1 }, { 440, 448, 200, 208, 0.18, 0.18, x = 1 }, { 440, 448, 208, 216, 0.18, 0.19, x = 1 }, { 440, 448, 296, 304, 0.71, 0.70, x = 1 },
        { 440, 448, 328, 336, 1.97, 1.96, x = 1 }, { 440, 448, 336, 344, 1.99, 1.99, x = 1 }, { 440, 448, 400, 408, 2.34, 2.35, x = 1 }, { 440, 448, 504, 512, 1.36, 1.37, x = 1 }, { 448, 456, 120, 128, 0.12, 0.13, x = 1 },
        { 448, 456, 128, 136, 0.13, 0.13, x = 1 }, { 448, 456, 160, 168, 0.16, 0.16, x = 1 }, { 448, 456, 208, 216, 0.19, 0.19, x = 1 }, { 448, 456, 296, 304, 0.69, 0.68, x = 1 }, { 448, 456, 328, 336, 1.96, 1.94, x = 1 },
        { 448, 456, 504, 512, 1.37, 1.39, x = 1 }, { 456, 464, 128, 136, 0.13, 0.14, x = 1 }, { 456, 464, 144, 152, 0.17, 0.16, x = 1 }, { 456, 464, 152, 160, 0.16, 0.16, x = 1 }, { 456, 464, 208, 216, 0.19, 0.33, x = 1 },
        { 456, 464, 216, 224, 0.19, 0.19, x = 1 }, { 456, 464, 296, 304, 0.68, 0.67, x = 1 }, { 456, 464, 328, 336, 1.93, 1.92, x = 1 }, { 456, 464, 504, 512, 1.39, 1.40, x = 1 }, { 464, 472, 128, 136, 0.14, 0.14, x = 1 },
        { 464, 472, 136, 144, 0.15, 0.15, x = 1 }, { 464, 472, 144, 152, 0.16, 0.15, x = 1 }, { 464, 472, 216, 224, 0.19, 0.19, x = 1 }, { 464, 472, 224, 232, 0.47, 0.20, x = 1 }, { 464, 472, 296, 304, 0.67, 0.66, x = 1 },
        { 464, 472, 328, 336, 1.92, 1.90, x = 1 }, { 464, 472, 496, 504, 1.41, 1.42, x = 1 }, { 472, 480, 128, 136, 0.14, 0.15, x = 1 }, { 472, 480, 136, 144, 0.15, 0.15, x = 1 }, { 472, 480, 224, 232, 0.20, 0.20, x = 1 },
        { 472, 480, 296, 304, 0.65, 0.64, x = 1 }, { 472, 480, 328, 336, 1.90, 1.89, x = 1 }, { 472, 480, 336, 344, 1.89, 1.88, x = 1 }, { 472, 480, 496, 504, 1.42, 1.43, x = 1 }, { 480, 488, 128, 136, 0.15, 0.37, x = 1 },
        { 480, 488, 224, 232, 0.20, 0.20, x = 1 }, { 480, 488, 296, 304, 0.64, 0.63, x = 1 }, { 480, 488, 336, 344, 1.88, 1.87, x = 1 }, { 480, 488, 344, 352, 1.87, 1.86, x = 1 }, { 480, 488, 488, 496, 1.44, 1.45, x = 1 },
        { 480, 488, 496, 504, 1.43, 1.44, x = 1 }, { 488, 496, 224, 232, 0.20, 0.20, x = 1 }, { 488, 496, 296, 304, 0.63, 0.62, x = 1 }, { 488, 496, 344, 352, 1.86, 1.85, x = 1 }, { 488, 496, 480, 488, 1.46, 1.47, x = 1 },
        { 488, 496, 488, 496, 1.45, 1.46, x = 1 }, { 496, 504, 224, 232, 0.20, 0.20, x = 1 }, { 496, 504, 296, 304, 0.62, 0.61, x = 1 }, { 496, 504, 344, 352, 1.84, 1.83, x = 1 }, { 496, 504, 352, 360, 1.83, 1.82, x = 1 },
        { 496, 504, 472, 480, 1.48, 1.49, x = 1 }, { 496, 504, 480, 488, 1.47, 1.48, x = 1 }, { 504, 512, 216, 224, 0.20, 0.20, x = 1 }, { 504, 512, 224, 232, 0.20, 0.23, x = 1 }, { 504, 512, 296, 304, 0.60, 0.59, x = 1 },
        { 504, 512, 352, 360, 1.81, 1.80, x = 1 }, { 504, 512, 360, 368, 1.81, 1.79, x = 1 }, { 504, 512, 472, 480, 1.49, 1.50, x = 1 }, { 512, 520, 208, 216, 0.20, 0.20, x = 1 }, { 512, 520, 216, 224, 0.20, 0.37, x = 1 },
        { 512, 520, 296, 304, 0.59, 0.58, x = 1 }, { 512, 520, 360, 368, 1.79, 2.02, x = 1 }, { 512, 520, 368, 376, 1.78, 1.77, x = 1 }, { 512, 520, 464, 472, 1.51, 1.52, x = 1 }, { 512, 520, 472, 480, 1.51, 1.52, x = 1 },
        { 520, 528, 200, 208, 0.20, 0.20, x = 1 }, { 520, 528, 296, 304, 0.58, 0.57, x = 1 }, { 520, 528, 376, 384, 1.76, 1.75, x = 1 }, { 520, 528, 384, 392, 1.92, 1.73, x = 1 }, { 520, 528, 456, 464, 1.56, 1.55, x = 1 },
        { 520, 528, 464, 472, 1.53, 1.54, x = 1 }, { 528, 536, 192, 200, 0.20, 0.20, x = 1 }, { 528, 536, 200, 208, 0.20, 0.34, x = 1 }, { 528, 536, 296, 304, 0.57, 0.55, x = 1 }, { 528, 536, 384, 392, 1.73, 1.72, x = 1 },
        { 528, 536, 392, 400, 1.71, 1.71, x = 1 }, { 528, 536, 400, 408, 1.69, 1.69, x = 1 }, { 528, 536, 408, 416, 1.67, 1.67, x = 1 }, { 528, 536, 416, 424, 1.65, 1.65, x = 1 }, { 528, 536, 424, 432, 1.63, 1.63, x = 1 },
        { 528, 536, 432, 440, 1.61, 1.61, x = 1 }, { 528, 536, 440, 448, 1.59, 1.59, x = 1 }, { 528, 536, 448, 456, 1.57, 1.57, x = 1 }, { 528, 536, 456, 464, 1.55, 1.55, x = 1 }, { 536, 544, 192, 200, 0.20, 0.20, x = 1 },
        { 536, 544, 296, 304, 0.55, 0.63, x = 1 }, { 536, 544, 304, 312, 0.55, 0.52, x = 1 }, { 544, 552, 192, 200, 0.20, 0.20, x = 1 }, { 544, 552, 304, 312, 0.52, 0.49, x = 1 }, { 552, 560, 192, 200, 0.20, 0.20, x = 1 },
        { 552, 560, 304, 312, 0.49, 0.46, x = 1 }, { 560, 568, 192, 200, 0.20, 0.34, x = 1 }, { 560, 568, 200, 208, 0.20, 0.20, x = 1 }, { 560, 568, 304, 312, 0.46, 0.45, x = 1 }, { 560, 568, 312, 320, 0.45, 0.44, x = 1 },
        { 568, 576, 200, 208, 0.20, 0.20, x = 1 }, { 568, 576, 208, 216, 0.20, 0.20, x = 1 }, { 568, 576, 312, 320, 0.44, 0.42, x = 1 }, { 576, 584, 208, 216, 0.20, 0.20, x = 1 }, { 576, 584, 216, 224, 0.20, 0.20, x = 1 },
        { 576, 584, 312, 320, 0.42, 0.42, x = 1 }, { 576, 584, 320, 328, 0.48, 0.41, x = 1 }, { 584, 592, 216, 224, 0.20, 0.20, x = 1 }, { 584, 592, 224, 232, 0.20, 0.19, x = 1 }, { 584, 592, 320, 328, 0.40, 0.39, x = 1 },
        { 592, 600, 224, 232, 0.19, 0.19, x = 1 }, { 592, 600, 232, 240, 0.19, 0.19, x = 1 }, { 592, 600, 320, 328, 0.39, 0.38, x = 1 }, { 600, 608, 232, 240, 0.19, 0.19, x = 1 }, { 600, 608, 240, 248, 0.18, 0.18, x = 1 },
        { 600, 608, 320, 328, 0.38, 0.38, x = 1 }, { 600, 608, 328, 336, 0.39, 0.36, x = 1 }, { 608, 616, 240, 248, 0.18, 0.18, x = 1 }, { 608, 616, 248, 256, 0.18, 0.18, x = 1 }, { 608, 616, 328, 336, 0.36, 0.35, x = 1 },
        { 616, 624, 248, 256, 0.18, 0.21, x = 1 }, { 616, 624, 256, 264, 0.19, 0.17, x = 1 }, { 616, 624, 328, 336, 0.35, 0.34, x = 1 }, { 624, 632, 256, 264, 0.17, 0.20, x = 1 }, { 624, 632, 264, 272, 0.20, 0.16, x = 1 },
        { 624, 632, 328, 336, 0.33, 0.32, x = 1 }, { 632, 640, 264, 272, 0.16, 0.17, x = 1 }, { 632, 640, 272, 280, 0.16, 0.16, x = 1 }, { 632, 640, 336, 344, 0.32, 0.30, x = 1 }, { 640, 648, 272, 280, 0.16, 0.15, x = 1 },
        { 640, 648, 336, 344, 0.30, 0.29, x = 1 }, { 648, 656, 272, 280, 0.15, 0.16, x = 1 }, { 648, 656, 280, 288, 0.15, 0.18, x = 1 }, { 648, 656, 336, 344, 0.29, 0.28, x = 1 }, { 656, 664, 272, 280, 0.16, 0.17, x = 1 },
        { 656, 664, 336, 344, 0.28, 0.26, x = 1 }, { 664, 672, 272, 280, 0.17, 0.17, x = 1 }, { 664, 672, 336, 344, 0.26, 0.25, x = 1 }, { 672, 680, 272, 280, 0.18, 0.18, x = 1 }, { 672, 680, 336, 344, 0.25, 0.24, x = 1 },
        { 680, 688, 216, 224, 0.23, 0.23, x = 1 }, { 680, 688, 224, 232, 0.23, 0.22, x = 1 }, { 680, 688, 232, 240, 0.25, 0.22, x = 1 }, { 680, 688, 240, 248, 0.28, 0.21, x = 1 }, { 680, 688, 264, 272, 0.19, 0.19, x = 1 },
        { 680, 688, 272, 280, 0.18, 0.21, x = 1 }, { 680, 688, 336, 344, 0.24, 0.24, x = 1 }, { 688, 696, 208, 216, 0.23, 0.24, x = 1 }, { 688, 696, 216, 224, 0.23, 0.24, x = 1 }, { 688, 696, 240, 248, 0.21, 0.34, x = 1 },
        { 688, 696, 248, 256, 0.21, 0.21, x = 1 }, { 688, 696, 256, 264, 0.21, 0.20, x = 1 }, { 688, 696, 264, 272, 0.19, 0.20, x = 1 }, { 688, 696, 328, 336, 0.23, 0.23, x = 1 }, { 688, 696, 336, 344, 0.24, 0.37, x = 1 },
        { 696, 704, 200, 208, 0.24, 0.25, x = 1 }, { 696, 704, 208, 216, 0.24, 0.24, x = 1 }, { 696, 704, 328, 336, 0.23, 0.23, x = 1 }, { 704, 712, 200, 208, 0.25, 0.25, x = 1 }, { 704, 712, 320, 328, 0.22, 0.21, x = 1 },
        { 712, 720, 192, 200, 0.26, 0.26, x = 1 }, { 712, 720, 200, 208, 0.25, 0.32, x = 1 }, { 712, 720, 312, 320, 0.21, 0.20, x = 1 }, { 720, 728, 184, 192, 0.44, 0.26, x = 1 }, { 720, 728, 192, 200, 0.26, 0.26, x = 1 },
        { 720, 728, 304, 312, 0.27, 0.19, x = 1 }, { 720, 728, 312, 320, 0.20, 0.22, x = 1 }, { 728, 736, 184, 192, 0.26, 0.27, x = 1 }, { 728, 736, 296, 304, 0.48, 0.18, x = 1 }, { 728, 736, 304, 312, 0.19, 0.19, x = 1 },
        { 736, 744, 176, 184, 0.28, 0.27, x = 1 }, { 736, 744, 184, 192, 0.27, 0.27, x = 1 }, { 736, 744, 296, 304, 0.18, 0.18, x = 1 }, { 744, 752, 176, 184, 0.27, 0.28, x = 1 }, { 744, 752, 288, 296, 0.18, 0.17, x = 1 },
        { 744, 752, 296, 304, 0.18, 0.21, x = 1 }, { 752, 760, 168, 176, 0.28, 0.28, x = 1 }, { 752, 760, 176, 184, 0.28, 0.28, x = 1 }, { 752, 760, 288, 296, 0.17, 0.16, x = 1 }, { 760, 768, 168, 176, 0.28, 0.29, x = 1 },
        { 760, 768, 192, 200, 0.26, 0.26, x = 1 }, { 760, 768, 200, 208, 0.25, 0.25, x = 1 }, { 760, 768, 208, 216, 0.24, 0.25, x = 1 }, { 760, 768, 216, 224, 0.28, 0.23, x = 1 }, { 760, 768, 280, 288, 0.16, 0.16, x = 1 },
        { 760, 768, 288, 296, 0.16, 0.16, x = 1 }, { 768, 776, 160, 168, 0.29, 0.30, x = 1 }, { 768, 776, 168, 176, 0.29, 0.29, x = 1 }, { 768, 776, 176, 184, 0.28, 0.28, x = 1 }, { 768, 776, 184, 192, 0.27, 0.27, x = 1 },
        { 768, 776, 192, 200, 0.26, 0.44, x = 1 }, { 768, 776, 216, 224, 0.23, 0.22, x = 1 }, { 768, 776, 280, 288, 0.16, 0.15, x = 1 }, { 776, 784, 104, 112, 0.30, 0.30, x = 1 }, { 776, 784, 112, 120, 0.30, 0.30, x = 1 },
        { 776, 784, 120, 128, 0.30, 0.30, x = 1 }, { 776, 784, 128, 136, 0.30, 0.30, x = 1 }, { 776, 784, 136, 144, 0.30, 0.30, x = 1 }, { 776, 784, 144, 152, 0.30, 0.30, x = 1 }, { 776, 784, 152, 160, 0.30, 0.30, x = 1 },
        { 776, 784, 160, 168, 0.30, 0.30, x = 1 }, { 776, 784, 168, 176, 0.29, 0.29, x = 1 }, { 776, 784, 176, 184, 0.28, 0.46, x = 1 }, { 776, 784, 224, 232, 0.22, 0.21, x = 1 }, { 776, 784, 280, 288, 0.15, 0.15, x = 1 },
        { 784, 792, 224, 232, 0.21, 0.21, x = 1 }, { 784, 792, 232, 240, 0.42, 0.20, x = 1 }, { 784, 792, 288, 296, 0.14, 0.14, x = 1 }, { 792, 800, 232, 240, 0.20, 0.20, x = 1 }, { 792, 800, 288, 296, 0.14, 0.14, x = 1 },
        { 800, 808, 232, 240, 0.20, 0.19, x = 1 }, { 800, 808, 240, 248, 0.19, 0.18, x = 1 }, { 800, 808, 288, 296, 0.14, 0.13, x = 1 }, { 808, 816, 240, 248, 0.18, 0.18, x = 1 }, { 808, 816, 296, 304, 0.13, 0.13, x = 1 },
        { 816, 824, 240, 248, 0.18, 0.22, x = 1 }, { 816, 824, 248, 256, 0.18, 0.17, x = 1 }, { 816, 824, 296, 304, 0.13, 0.12, x = 1 }, { 824, 832, 248, 256, 0.17, 0.16, x = 1 }, { 824, 832, 296, 304, 0.12, 0.12, x = 1 },
        { 832, 840, 248, 256, 0.16, 0.17, x = 1 }, { 832, 840, 256, 264, 0.15, 0.15, x = 1 }, { 832, 840, 264, 272, 0.14, 0.14, x = 1 }, { 832, 840, 296, 304, 0.12, 0.13, x = 1 }, { 832, 840, 304, 312, 0.12, 0.11, x = 1 },
        { 840, 848, 264, 272, 0.14, 0.14, x = 1 }, { 840, 848, 272, 280, 0.13, 0.13, x = 1 }, { 840, 848, 280, 288, 0.12, 0.12, x = 1 }, { 840, 848, 296, 304, 0.13, 0.11, x = 1 }, { 840, 848, 304, 312, 0.11, 0.11, x = 1 },
        { 848, 856, 280, 288, 0.12, 0.12, x = 1 }, { 848, 856, 288, 296, 0.11, 0.11, x = 1 }, { 848, 856, 296, 304, 0.11, 0.10, x = 1 }, { 856, 864, 296, 304, 0.10, 0.10, x = 1 },
        slope = true, up = { { 625.5, 335.2, 591.3, 324.6 }, { 470.0, 299.2, 432.0, 299.9 }, { 335.7, 392.1, 342.9, 426.2 }, { 443.4, 506.6, 477.5, 500.2 }, { 531.4, 422.4, 530.6, 392.1 }, { 418.8, 359.5, 404.7, 376.9 } },
    },
    -- 대성당 (2026-12-31 · 높이는 어림): 정원 단 · 정문 계단 · 제단 계단
    [305] = {
        { 408, 414, 198, 204, 0.95, 0.95, x = 1 }, { 414, 420, 198, 204, 0.95, 0.95, x = 1 }, { 420, 426, 198, 204, 0.95, 0.95, x = 1 }, { 426, 432, 198, 204, 0.95, 0.95, x = 1 }, { 432, 438, 198, 204, 0.95, 0.95, x = 1 },
        { 438, 444, 192, 198, 0.95, 0.95, x = 1 }, { 438, 444, 198, 204, 0.95, 0.95, x = 1 }, { 444, 450, 198, 204, 0.95, 0.95, x = 1 }, { 450, 456, 198, 204, 0.95, 0.95, x = 1 }, { 456, 462, 198, 204, 0.95, 0.95, x = 1 },
        { 462, 468, 198, 204, 0.95, 0.95, x = 1 }, { 468, 474, 198, 204, 0.95, 0.95, x = 1 }, { 474, 480, 198, 204, 1.04, 1.07, x = 1 }, { 480, 486, 198, 204, 1.07, 1.07, x = 1 }, { 480, 486, 204, 210, 0.95, 0.95, x = 1 },
        { 486, 492, 138, 144, 1.20, 1.20, x = 1 }, { 486, 492, 144, 150, 1.20, 1.20, x = 1 }, { 486, 492, 150, 156, 1.20, 1.20, x = 1 }, { 486, 492, 156, 162, 1.20, 1.20, x = 1 }, { 486, 492, 162, 168, 1.20, 1.20, x = 1 },
        { 486, 492, 168, 174, 1.20, 1.20, x = 1 }, { 486, 492, 174, 180, 1.20, 1.20, x = 1 }, { 486, 492, 180, 186, 1.20, 1.20, x = 1 }, { 486, 492, 186, 192, 1.20, 1.20, x = 1 }, { 486, 492, 198, 204, 1.07, 1.07, x = 1 },
        { 486, 492, 204, 210, 0.95, 0.95, x = 1 }, { 486, 492, 210, 216, 0.95, 0.95, x = 1 }, { 486, 492, 216, 222, 0.95, 0.95, x = 1 }, { 486, 492, 222, 228, 0.95, 0.95, x = 1 }, { 486, 492, 228, 234, 0.95, 0.95, x = 1 },
        { 486, 492, 234, 240, 0.95, 0.95, x = 1 }, { 486, 492, 240, 246, 0.95, 0.95, x = 1 }, { 486, 492, 246, 252, 0.95, 0.95, x = 1 }, { 486, 492, 258, 264, 0.95, 0.95, x = 1 }, { 486, 492, 264, 270, 0.95, 0.95, x = 1 },
        { 486, 492, 270, 276, 0.95, 0.95, x = 1 }, { 486, 492, 276, 282, 0.95, 0.95, x = 1 }, { 486, 492, 288, 294, 0.95, 0.95, x = 1 }, { 486, 492, 294, 300, 0.95, 0.95, x = 1 }, { 486, 492, 300, 306, 0.95, 0.95, x = 1 },
        { 486, 492, 306, 312, 0.95, 0.95, x = 1 }, { 486, 492, 312, 318, 0.78, 0.78, x = 1 }, { 486, 492, 324, 330, 0.37, 0.37, x = 1 }, { 486, 492, 552, 558, 0.04, 0.00, x = 1 }, { 492, 498, 108, 114, 1.20, 1.20, x = 1 },
        { 492, 498, 114, 120, 1.20, 1.20, x = 1 }, { 492, 498, 120, 126, 1.20, 1.20, x = 1 }, { 492, 498, 126, 132, 1.20, 1.20, x = 1 }, { 492, 498, 132, 138, 1.20, 1.20, x = 1 }, { 492, 498, 186, 192, 1.20, 1.20, x = 1 },
        { 492, 498, 192, 198, 1.15, 1.15, x = 1 }, { 492, 498, 198, 204, 1.07, 1.07, x = 1 }, { 492, 498, 312, 318, 0.78, 0.78, x = 1 }, { 492, 498, 318, 324, 0.59, 0.59, x = 1 }, { 492, 498, 324, 330, 0.37, 0.37, x = 1 },
        { 498, 504, 192, 198, 1.15, 1.15, x = 1 }, { 498, 504, 198, 204, 1.07, 1.07, x = 1 }, { 498, 504, 324, 330, 0.37, 0.37, x = 1 }, { 498, 504, 330, 336, 0.35, 0.35, x = 1 }, { 504, 510, 192, 198, 1.15, 0.95, x = 1 },
        { 504, 510, 198, 204, 1.07, 0.95, x = 1 }, { 504, 510, 330, 336, 0.35, 0.35, x = 1 }, { 510, 516, 192, 198, 0.95, 0.95, x = 1 }, { 510, 516, 198, 204, 0.95, 0.95, x = 1 }, { 510, 516, 330, 336, 0.35, 0.35, x = 1 },
        { 510, 516, 336, 342, 0.35, 0.35, x = 1 }, { 516, 522, 192, 198, 0.95, 0.95, x = 1 }, { 516, 522, 198, 204, 0.95, 0.95, x = 1 }, { 516, 522, 336, 342, 0.35, 0.35, x = 1 }, { 516, 522, 414, 420, 0.35, 0.35, x = 1 },
        { 516, 522, 420, 426, 0.28, 0.28, x = 1 }, { 516, 522, 426, 432, 0.21, 0.21, x = 1 }, { 516, 522, 432, 438, 0.07, 0.07, x = 1 }, { 522, 528, 192, 198, 0.95, 0.95, x = 1 }, { 522, 528, 198, 204, 0.95, 0.95, x = 1 },
        { 522, 528, 336, 342, 0.35, 0.35, x = 1 }, { 522, 528, 342, 348, 0.35, 0.35, x = 1 }, { 522, 528, 408, 414, 0.35, 0.35, x = 1 }, { 522, 528, 414, 420, 0.35, 0.35, x = 1 }, { 528, 534, 198, 204, 0.95, 0.95, x = 1 },
        { 528, 534, 342, 348, 0.35, 0.35, x = 1 }, { 528, 534, 348, 354, 0.35, 0.35, x = 1 }, { 528, 534, 402, 408, 0.35, 0.35, x = 1 }, { 528, 534, 408, 414, 0.35, 0.35, x = 1 }, { 534, 540, 192, 198, 0.95, 0.95, x = 1 },
        { 534, 540, 198, 204, 0.95, 0.95, x = 1 }, { 534, 540, 348, 354, 0.35, 0.35, x = 1 }, { 534, 540, 354, 360, 0.35, 0.35, x = 1 }, { 534, 540, 402, 408, 0.35, 0.35, x = 1 }, { 540, 546, 192, 198, 0.95, 0.95, x = 1 },
        { 540, 546, 198, 204, 0.95, 0.95, x = 1 }, { 540, 546, 354, 360, 0.35, 0.35, x = 1 }, { 540, 546, 360, 366, 0.35, 0.35, x = 1 }, { 540, 546, 366, 372, 0.35, 0.35, x = 1 }, { 540, 546, 396, 402, 0.35, 0.35, x = 1 },
        { 540, 546, 402, 408, 0.35, 0.35, x = 1 }, { 546, 552, 192, 198, 0.95, 0.95, x = 1 }, { 546, 552, 366, 372, 0.35, 0.35, x = 1 }, { 546, 552, 372, 378, 0.35, 0.35, x = 1 }, { 546, 552, 378, 384, 0.35, 0.35, x = 1 },
        { 546, 552, 384, 390, 0.35, 0.35, x = 1 }, { 546, 552, 390, 396, 0.35, 0.35, x = 1 }, { 546, 552, 396, 402, 0.35, 0.35, x = 1 }, { 552, 558, 162, 168, 0.95, 0.95, x = 1 }, { 552, 558, 192, 198, 0.95, 0.95, x = 1 },
        { 558, 564, 162, 168, 0.95, 0.95, x = 1 }, { 558, 564, 192, 198, 0.95, 0.95, x = 1 }, { 564, 570, 162, 168, 0.95, 0.95, x = 1 }, { 564, 570, 192, 198, 0.95, 0.95, x = 1 }, { 570, 576, 162, 168, 0.95, 0.95, x = 1 },
        { 570, 576, 168, 174, 0.95, 0.95, x = 1 }, { 570, 576, 174, 180, 0.95, 0.95, x = 1 }, { 570, 576, 180, 186, 0.95, 0.95, x = 1 }, { 570, 576, 186, 192, 0.95, 0.95, x = 1 }, { 570, 576, 192, 198, 0.95, 0.95, x = 1 },
        slope = true, up = { { 518.9, 439.3, 518.9, 418.2 }, { 491.1, 326.9, 491.1, 305.9 }, { 490.4, 208.6, 489.7, 189.3 } },
    },
    -- 울다만 (2026-12-31 · 높이는 어림): 모형 높이를 길이 지나는 칸마다 옮겨 적음
    [230] = {
        { 216, 228, 168, 180, 0.45, 0.45 }, { 228, 240, 168, 180, 0.45, 0.45 }, { 240, 252, 168, 180, 0.45, 0.45 }, { 252, 264, 156, 168, 0.45, 0.45 }, { 264, 276, 144, 156, 0.45, 0.45 }, { 264, 276, 204, 216, -0.10, -0.10 },
        { 264, 276, 216, 228, -0.10, -0.09 }, { 264, 276, 228, 240, -0.09, -0.09 }, { 276, 288, 144, 156, 0.45, 0.45 }, { 276, 288, 216, 228, -0.08, -0.07 }, { 276, 288, 408, 420, 0.02, 0.14 }, { 276, 288, 420, 432, 0.15, 0.15 },
        { 276, 288, 432, 444, 0.15, 0.22 }, { 276, 288, 444, 456, 0.23, 0.25 }, { 276, 288, 456, 468, 0.25, 0.25 }, { 288, 300, 144, 156, 0.45, 0.45 }, { 288, 300, 156, 168, 0.45, 0.45 }, { 288, 300, 216, 228, -0.04, -0.05 },
        { 288, 300, 384, 396, -0.00, -0.04 }, { 288, 300, 396, 408, -0.04, -0.03 }, { 288, 300, 408, 420, -0.01, 0.13 }, { 288, 300, 456, 468, 0.25, 0.25 }, { 288, 300, 468, 480, 0.24, 0.23 }, { 300, 312, 156, 168, 0.45, 0.32 },
        { 300, 312, 168, 180, 0.29, 0.08 }, { 300, 312, 216, 228, -0.03, -0.05 }, { 300, 312, 228, 240, -0.05, -0.04 }, { 312, 324, 168, 180, 0.07, 0.04 }, { 312, 324, 180, 192, 0.03, 0.01 }, { 312, 324, 216, 228, -0.01, -0.03 },
        { 312, 324, 228, 240, -0.03, -0.02 }, { 312, 324, 360, 372, 0.09, 0.07 }, { 312, 324, 372, 384, 0.07, 0.03 }, { 324, 336, 168, 180, 0.05, 0.05 }, { 324, 336, 180, 192, 0.05, 0.03 }, { 324, 336, 360, 372, 0.10, 0.10 },
        { 336, 348, 180, 192, 0.05, 0.05 }, { 336, 348, 360, 372, 0.11, 0.11 }, { 348, 360, 180, 192, 0.05, 0.05 }, { 348, 360, 240, 252, 0.04, 0.04 }, { 348, 360, 252, 264, 0.05, 0.07 }, { 348, 360, 360, 372, 0.14, 0.14 },
        { 348, 360, 372, 384, 0.14, 0.15 }, { 348, 360, 384, 396, 0.15, 0.15 }, { 360, 372, 180, 192, 0.07, 0.06 }, { 360, 372, 192, 204, 0.06, 0.07 }, { 360, 372, 252, 264, 0.10, 0.10 }, { 360, 372, 324, 336, 0.19, 0.17 },
        { 360, 372, 336, 348, 0.16, 0.15 }, { 360, 372, 348, 360, 0.15, 0.15 }, { 360, 372, 360, 372, 0.15, 0.15 }, { 360, 372, 384, 396, 0.15, 0.15 }, { 360, 372, 396, 408, 0.15, 0.18 }, { 360, 372, 408, 420, 0.19, 0.20 },
        { 360, 372, 420, 432, 0.20, 0.20 }, { 360, 372, 480, 492, 0.60, 0.60 }, { 372, 384, 192, 204, 0.09, 0.09 }, { 372, 384, 252, 264, 0.11, 0.10 }, { 372, 384, 324, 336, 0.20, 0.19 }, { 372, 384, 420, 432, 0.20, 0.21 },
        { 372, 384, 480, 492, 0.60, 0.60 }, { 384, 396, 204, 216, 0.10, 0.10 }, { 384, 396, 240, 252, 0.19, 0.20 }, { 384, 396, 252, 264, 0.20, 0.18 }, { 384, 396, 324, 336, 0.21, 0.21 }, { 384, 396, 420, 432, 0.24, 0.25 },
        { 384, 396, 480, 492, 0.60, 0.60 }, { 396, 408, 48, 60, 0.60, 0.60 }, { 396, 408, 60, 72, 0.60, 0.60 }, { 396, 408, 72, 84, 0.60, 0.60 }, { 396, 408, 84, 96, 0.60, 0.60 }, { 396, 408, 204, 216, 0.10, 0.10 },
        { 396, 408, 216, 228, 0.10, 0.13 }, { 396, 408, 240, 252, 0.25, 0.27 }, { 396, 408, 324, 336, 0.31, 0.30 }, { 396, 408, 432, 444, 0.25, 0.26 }, { 396, 408, 480, 492, 0.49, 0.49 }, { 408, 420, 48, 60, 0.60, 0.60 },
        { 408, 420, 96, 108, 0.60, 0.60 }, { 408, 420, 108, 120, 0.60, 0.60 }, { 408, 420, 216, 228, 0.11, 0.11 }, { 408, 420, 240, 252, 0.25, 0.33 }, { 408, 420, 252, 264, 0.34, 0.35 }, { 408, 420, 264, 276, 0.36, 0.45 },
        { 408, 420, 324, 336, 0.35, 0.34 }, { 408, 420, 432, 444, 0.28, 0.30 }, { 408, 420, 480, 492, 0.33, 0.34 }, { 420, 432, 36, 48, 0.60, 0.60 }, { 420, 432, 120, 132, 0.60, 0.60 }, { 420, 432, 132, 144, 0.60, 0.60 },
        { 420, 432, 144, 156, 0.60, 0.60 }, { 420, 432, 204, 216, 0.13, 0.12 }, { 420, 432, 216, 228, 0.12, 0.13 }, { 420, 432, 264, 276, 0.43, 0.50 }, { 420, 432, 324, 336, 0.35, 0.34 }, { 420, 432, 432, 444, 0.30, 0.30 },
        { 420, 432, 444, 456, 0.30, 0.31 }, { 420, 432, 468, 480, 0.33, 0.34 }, { 420, 432, 480, 492, 0.34, 0.35 }, { 432, 444, 36, 48, 0.60, 0.60 }, { 432, 444, 144, 156, 0.60, 0.60 }, { 432, 444, 156, 168, 0.60, 0.60 },
        { 432, 444, 168, 180, 0.60, 0.60 }, { 432, 444, 204, 216, 0.22, 0.15 }, { 432, 444, 264, 276, 0.42, 0.46 }, { 432, 444, 324, 336, 0.33, 0.31 }, { 432, 444, 444, 456, 0.31, 0.34 }, { 432, 444, 456, 468, 0.34, 0.35 },
        { 432, 444, 468, 480, 0.35, 0.35 }, { 432, 444, 480, 492, 0.35, 0.35 }, { 444, 456, 36, 48, 0.60, 0.60 }, { 444, 456, 48, 60, 0.60, 0.60 }, { 444, 456, 168, 180, 0.60, 0.60 }, { 444, 456, 180, 192, 0.60, 0.53 },
        { 444, 456, 192, 204, 0.46, 0.16 }, { 444, 456, 204, 216, 0.15, 0.15 }, { 444, 456, 276, 288, 0.45, 0.45 }, { 444, 456, 324, 336, 0.34, 0.30 }, { 444, 456, 480, 492, 0.35, 0.35 }, { 456, 468, 48, 60, 0.60, 0.60 },
        { 456, 468, 60, 72, 0.60, 0.60 }, { 456, 468, 72, 84, 0.60, 0.18 }, { 456, 468, 276, 288, 0.51, 0.49 }, { 456, 468, 312, 324, 0.38, 0.35 }, { 456, 468, 324, 336, 0.35, 0.33 }, { 456, 468, 480, 492, 0.35, 0.35 },
        { 468, 480, 276, 288, 0.55, 0.50 }, { 468, 480, 288, 300, 0.50, 0.49 }, { 468, 480, 300, 312, 0.49, 0.39 }, { 468, 480, 312, 324, 0.37, 0.35 }, { 468, 480, 480, 492, 0.35, 0.35 }, { 480, 492, 396, 408, 0.25, 0.25 },
        { 480, 492, 480, 492, 0.36, 0.36 }, { 492, 504, 480, 492, 0.71, 0.71 }, { 504, 516, 480, 492, 0.90, 0.88 }, { 516, 528, 480, 492, 0.88, 0.88 }, { 528, 540, 408, 420, 0.72, 0.82 }, { 528, 540, 480, 492, 0.90, 0.90 },
        { 528, 540, 492, 504, 0.90, 0.87 }, { 528, 540, 504, 516, 0.86, 0.84 }, { 528, 540, 516, 528, 0.84, 0.85 }, { 528, 540, 528, 540, 0.86, 0.87 }, { 528, 540, 540, 552, 0.87, 0.85 }, { 540, 552, 540, 552, 0.90, 0.88 },
        { 552, 564, 540, 552, 0.89, 0.86 }, { 564, 576, 492, 504, 0.90, 0.90 }, { 564, 576, 504, 516, 0.90, 0.88 }, { 564, 576, 516, 528, 0.88, 0.85 }, { 564, 576, 528, 540, 0.85, 0.84 }, { 564, 576, 540, 552, 0.83, 0.77 },
        { 564, 576, 552, 564, 0.76, 0.75 }, { 564, 576, 564, 576, 0.75, 0.70 }, { 576, 588, 492, 504, 0.90, 0.90 }, { 576, 588, 564, 576, 0.64, 0.60 }, { 576, 588, 576, 588, 0.60, 0.57 }, { 576, 588, 600, 612, 0.41, 0.36 },
        { 576, 588, 612, 624, 0.36, 0.36 }, { 588, 600, 492, 504, 0.93, 0.93 }, { 588, 600, 576, 588, 0.59, 0.50 }, { 588, 600, 588, 600, 0.46, 0.40 }, { 588, 600, 600, 612, 0.40, 0.40 }, { 600, 612, 492, 504, 0.99, 0.99 },
        { 612, 624, 492, 504, 1.00, 1.00 }, { 612, 624, 504, 516, 1.00, 0.98 }, { 612, 624, 516, 528, 0.97, 0.95 }, { 612, 624, 528, 540, 0.95, 0.94 }, { 624, 636, 528, 540, 0.99, 0.99 }, { 624, 636, 540, 552, 0.99, 0.97 },
        { 636, 648, 540, 552, 1.00, 0.99 }, { 648, 660, 480, 492, 1.00, 1.00 }, { 648, 660, 492, 504, 1.00, 0.99 }, { 648, 660, 504, 516, 0.98, 0.97 }, { 648, 660, 516, 528, 0.97, 0.98 }, { 648, 660, 528, 540, 0.98, 0.99 },
        { 648, 660, 540, 552, 0.99, 0.97 }, { 660, 672, 480, 492, 1.00, 1.00 }, { 672, 684, 480, 492, 0.99, 0.98 },
        slope = true, up = { { 486.9, 484.2, 506.2, 484.2 }, { 408.8, 489.8, 394.0, 490.2 }, { 313.7, 177.5, 301.0, 163.4 }, { 455.7, 203.6, 449.0, 185.7 } },
    },
    [231] = {
        { 648, 660, 264, 276, 0.95, 0.95 }, { 648, 660, 276, 288, 0.95, 0.95 }, { 648, 660, 288, 300, 0.95, 0.95 }, { 648, 660, 300, 312, 0.95, 0.95 }, { 648, 660, 396, 408, 0.11, 0.00 }, { 660, 672, 300, 312, 0.95, 0.95 },
        { 660, 672, 312, 324, 0.95, 0.86 }, { 660, 672, 324, 336, 0.84, 0.73 }, { 660, 672, 396, 408, 0.05, 0.00 }, { 672, 684, 324, 336, 0.77, 0.66 }, { 672, 684, 336, 348, 0.64, 0.53 }, { 672, 684, 348, 360, 0.51, 0.40 },
        { 672, 684, 384, 396, 0.11, 0.00 }, { 684, 696, 348, 360, 0.44, 0.33 }, { 684, 696, 360, 372, 0.31, 0.20 }, { 684, 696, 372, 384, 0.18, 0.07 }, { 684, 696, 384, 396, 0.05, 0.00 }, { 696, 708, 372, 384, 0.11, 0.00 },
        slope = true, up = { { 690.9, 370.7, 670.8, 331.1 } },
    },
    -- 알카즈 감옥 (2026-12-31 · 높이는 어림): 입구 계단 · 아래층 계단만 높낮이가 있어요
    [1029941] = {
        { 240, 246, 258, 264, 0.00, -0.10 }, { 240, 246, 264, 270, -0.13, -0.28 }, { 240, 246, 270, 276, -0.28, -0.51 }, { 240, 246, 276, 282, -0.55, -0.69 }, { 240, 246, 282, 288, -0.73, -0.96 }, { 240, 246, 288, 294, -0.96, -1.06 },
        { 348, 354, 18, 24, 1.70, 1.64 }, { 348, 354, 24, 30, 1.60, 1.55 }, { 348, 354, 30, 36, 1.55, 1.50 }, { 348, 354, 36, 42, 1.50, 1.50 }, { 348, 354, 42, 48, 1.50, 1.50 }, { 348, 354, 48, 54, 1.50, 1.50 },
        { 348, 354, 54, 60, 1.50, 1.50 }, { 348, 354, 60, 66, 1.50, 1.31 }, { 354, 360, 54, 60, 1.50, 1.50 }, { 354, 360, 60, 66, 1.50, 1.31 }, { 354, 360, 66, 72, 1.31, 1.31 }, { 354, 360, 72, 78, 1.31, 1.13 },
        { 354, 360, 78, 84, 1.12, 1.12 }, { 354, 360, 84, 90, 1.12, 0.94 }, { 354, 360, 90, 96, 0.94, 0.94 }, { 354, 360, 96, 102, 0.94, 0.75 }, { 354, 360, 102, 108, 0.75, 0.75 }, { 354, 360, 108, 114, 0.75, 0.56 },
        { 354, 360, 114, 120, 0.56, 0.56 }, { 354, 360, 120, 126, 0.56, 0.37 }, { 354, 360, 126, 132, 0.37, 0.37 }, { 354, 360, 132, 138, 0.32, 0.19 }, { 354, 360, 138, 144, 0.19, 0.18 }, { 354, 360, 144, 150, 0.14, 0.00 },
        slope = true, up = { { 358.2, 149.6, 356.4, 58.0 }, { 244.1, 291.8, 245.3, 261.3 } },
    },
    [1029942] = {
        { 240, 246, 294, 300, 0.79, 0.97 }, { 240, 246, 300, 306, 0.96, 0.82 }, { 240, 246, 306, 312, 0.79, 0.56 }, { 240, 246, 312, 318, 0.55, 0.41 }, { 240, 246, 318, 324, 0.37, 0.14 }, { 240, 246, 324, 330, 0.14, 0.00 },
        slope = true, up = { { 241.1, 328.0, 241.8, 297.8 } },
    },
    -- 줄파락 (2026-12-31 · 높이는 어림): 피라미드 · 단상만 높아요
    [219] = {
        { 216, 222, 102, 108, 2.10, 2.10, x = 1 }, { 228, 234, 114, 120, 2.10, 2.10, x = 1 }, { 234, 240, 114, 120, 2.10, 2.10, x = 1 }, { 240, 246, 114, 120, 2.10, 2.10, x = 1 }, { 246, 252, 114, 120, 2.10, 2.10, x = 1 },
        { 252, 258, 114, 120, 2.10, 2.10, x = 1 }, { 258, 264, 114, 120, 2.10, 1.78, x = 1 }, { 264, 270, 114, 120, 1.70, 1.33, x = 1 }, { 270, 276, 114, 120, 1.25, 0.89, x = 1 }, { 276, 282, 114, 120, 0.81, 0.40, x = 1 },
        { 282, 288, 108, 114, 0.32, 0.01, x = 1 }, { 282, 288, 114, 120, 0.32, 0.01, x = 1 }, { 306, 312, 264, 270, -0.09, -0.00, x = 1 }, { 306, 312, 270, 276, -0.30, -0.25, x = 1 }, { 312, 318, 270, 276, -0.17, -0.00, x = 1 },
        { 432, 438, 240, 246, 0.00, 0.26, x = 1 }, { 438, 444, 240, 246, 0.29, 0.30, x = 1 }, { 444, 450, 240, 246, 0.30, 0.30, x = 1 },
        slope = true, up = { { 286.2, 116.4, 260.7, 116.4 }, { 427.3, 231.0, 446.4, 244.8 } },
    },
    -- 마라우돈 (2026-12-31 · 높이는 어림): 모형 높이를 길이 지나는 칸마다 옮겨 적음
    [280] = {
        { 144, 156, 396, 408, -0.18, -0.16 }, { 156, 168, 216, 228, 0.90, 0.90 }, { 156, 168, 396, 408, -0.95, -0.89 }, { 168, 180, 216, 228, 0.90, 0.90 }, { 168, 180, 228, 240, 0.90, 0.90 }, { 168, 180, 396, 408, -0.95, -0.95 },
        { 180, 192, 228, 240, 0.89, 0.89 }, { 180, 192, 396, 408, -0.95, -0.95 }, { 192, 204, 228, 240, 0.87, 0.86 }, { 192, 204, 240, 252, 0.86, 0.84 }, { 192, 204, 396, 408, -0.95, -0.95 }, { 192, 204, 408, 420, -0.95, -0.52 },
        { 204, 216, 228, 240, 0.85, 0.84 }, { 204, 216, 240, 252, 0.84, 0.83 }, { 204, 216, 252, 264, 0.83, 0.82 }, { 204, 216, 264, 276, 0.82, 0.84 }, { 204, 216, 276, 288, 0.85, 0.88 }, { 204, 216, 288, 300, 0.88, 0.90 },
        { 204, 216, 408, 420, -0.62, -0.32 }, { 204, 216, 420, 432, -0.33, -0.60 }, { 216, 228, 228, 240, 0.86, 0.86 }, { 216, 228, 288, 300, 0.88, 0.89 }, { 216, 228, 300, 312, 0.89, 0.89 }, { 216, 228, 432, 444, -0.57, -0.38 },
        { 216, 228, 444, 456, -0.38, -0.60 }, { 228, 240, 240, 252, 0.88, 0.88 }, { 228, 240, 300, 312, 0.84, 0.80 }, { 228, 240, 420, 432, -0.42, -0.60 }, { 228, 240, 456, 468, -0.60, -0.60 }, { 228, 240, 468, 480, -0.60, -0.60 },
        { 240, 252, 240, 252, 0.90, 0.89 }, { 240, 252, 300, 312, 0.72, 0.62 }, { 240, 252, 480, 492, -0.60, -0.49 }, { 240, 252, 492, 504, -0.38, -0.38 }, { 252, 264, 240, 252, 0.90, 0.90 }, { 252, 264, 288, 300, 0.81, 0.76 },
        { 252, 264, 468, 480, -0.39, -0.35 }, { 252, 264, 480, 492, -0.35, -0.35 }, { 252, 264, 492, 504, -0.35, -0.35 }, { 252, 264, 504, 516, -0.34, -0.34 }, { 252, 264, 516, 528, -0.34, -0.34 }, { 252, 264, 540, 552, -0.39, -0.39 },
        { 252, 264, 552, 564, -0.40, -0.40 }, { 264, 276, 240, 252, 0.89, 0.89 }, { 264, 276, 288, 300, 0.88, 0.87 }, { 264, 276, 456, 468, -0.59, -0.30 }, { 264, 276, 468, 480, -0.31, -0.33 }, { 264, 276, 528, 540, -0.34, -0.37 },
        { 264, 276, 540, 552, -0.37, -0.39 }, { 264, 276, 552, 564, -0.40, -0.40 }, { 264, 276, 564, 576, -0.40, -0.40 }, { 264, 276, 576, 588, -0.39, -0.38 }, { 264, 276, 588, 600, -0.37, -0.60 }, { 276, 288, 252, 264, 0.86, 0.84 },
        { 276, 288, 288, 300, 0.89, 0.89 }, { 276, 288, 444, 456, -0.32, -0.19 }, { 276, 288, 456, 468, -0.20, -0.24 }, { 276, 288, 588, 600, -0.36, -0.35 }, { 288, 300, 252, 264, 0.83, 0.83 }, { 288, 300, 288, 300, 0.85, 0.82 },
        { 288, 300, 432, 444, -0.12, -0.11 }, { 288, 300, 444, 456, -0.12, -0.13 }, { 288, 300, 588, 600, -0.35, -0.35 }, { 300, 312, 252, 264, 0.84, 0.83 }, { 300, 312, 288, 300, 0.80, 0.74 }, { 300, 312, 432, 444, -0.10, -0.10 },
        { 300, 312, 552, 564, -0.31, -0.33 }, { 300, 312, 564, 576, -0.34, -0.35 }, { 300, 312, 576, 588, -0.35, -0.35 }, { 300, 312, 588, 600, -0.35, -0.35 }, { 312, 324, 252, 264, 0.87, 0.85 }, { 312, 324, 288, 300, 0.85, 0.83 },
        { 312, 324, 432, 444, -0.10, -0.10 }, { 312, 324, 516, 528, -0.30, -0.30 }, { 312, 324, 528, 540, -0.30, -0.30 }, { 312, 324, 540, 552, -0.30, -0.30 }, { 312, 324, 552, 564, -0.31, -0.32 }, { 324, 336, 240, 252, 0.90, 0.89 },
        { 324, 336, 252, 264, 0.89, 0.87 }, { 324, 336, 288, 300, 0.89, 0.89 }, { 324, 336, 432, 444, -0.09, -0.09 }, { 324, 336, 504, 516, -0.25, -0.28 }, { 324, 336, 516, 528, -0.28, -0.29 }, { 336, 348, 216, 228, 0.89, 0.90 },
        { 336, 348, 228, 240, 0.90, 0.90 }, { 336, 348, 240, 252, 0.90, 0.90 }, { 336, 348, 288, 300, 0.90, 0.90 }, { 336, 348, 432, 444, -0.00, -0.01 }, { 336, 348, 504, 516, -0.07, -0.16 }, { 348, 360, 60, 72, 0.91, 0.91 },
        { 348, 360, 72, 84, 0.91, 0.91 }, { 348, 360, 180, 192, 0.86, 0.85 }, { 348, 360, 192, 204, 0.86, 0.86 }, { 348, 360, 204, 216, 0.87, 0.88 }, { 348, 360, 288, 300, 0.88, 0.88 }, { 348, 360, 300, 312, 0.88, 0.85 },
        { 348, 360, 432, 444, 0.08, 0.09 }, { 348, 360, 444, 456, 0.08, 0.07 }, { 348, 360, 504, 516, 0.40, 0.15 }, { 348, 360, 540, 552, -0.19, -0.47 }, { 348, 360, 552, 564, -0.53, -0.65 }, { 360, 372, 60, 72, 0.92, 0.92 },
        { 360, 372, 84, 96, 0.92, 0.91 }, { 360, 372, 96, 108, 0.91, 0.90 }, { 360, 372, 108, 120, 0.90, 0.90 }, { 360, 372, 120, 132, 0.90, 0.90 }, { 360, 372, 132, 144, 0.90, 0.90 }, { 360, 372, 144, 156, 0.90, 0.89 },
        { 360, 372, 156, 168, 0.89, 0.88 }, { 360, 372, 168, 180, 0.88, 0.86 }, { 360, 372, 300, 312, 0.82, 0.78 }, { 360, 372, 432, 444, 0.10, 0.10 }, { 360, 372, 492, 504, 0.60, 0.45 }, { 360, 372, 528, 540, -0.15, -0.15 },
        { 360, 372, 540, 552, -0.17, -0.47 }, { 360, 372, 552, 564, -0.53, -0.65 }, { 372, 384, 72, 84, 0.94, 0.94 }, { 372, 384, 300, 312, 0.75, 0.74 }, { 372, 384, 312, 324, 0.73, 0.73 }, { 372, 384, 420, 432, 0.11, 0.10 },
        { 372, 384, 432, 444, 0.10, 0.10 }, { 372, 384, 468, 480, 0.60, 0.60 }, { 372, 384, 480, 492, 0.60, 0.60 }, { 372, 384, 492, 504, 0.60, 0.45 }, { 372, 384, 516, 528, 0.10, -0.13 }, { 372, 384, 528, 540, -0.13, -0.13 },
        { 372, 384, 564, 576, -0.65, -0.40 }, { 384, 396, 72, 84, 0.97, 0.97 }, { 384, 396, 324, 336, 0.74, 0.75 }, { 384, 396, 336, 348, 0.75, 0.73 }, { 384, 396, 408, 420, 0.27, -0.07 }, { 384, 396, 420, 432, 0.13, 0.12 },
        { 384, 396, 492, 504, 0.60, 0.45 }, { 384, 396, 504, 516, 0.40, 0.15 }, { 384, 396, 528, 540, -0.10, -0.10 }, { 384, 396, 564, 576, -0.65, -0.39 }, { 384, 396, 576, 588, -0.39, -0.39 }, { 396, 408, 72, 84, 0.98, 0.99 },
        { 396, 408, 84, 96, 0.99, 0.99 }, { 396, 408, 336, 348, 0.75, 0.74 }, { 396, 408, 348, 360, 0.73, 0.64 }, { 396, 408, 396, 408, 0.43, 0.38 }, { 396, 408, 408, 420, 0.36, 0.26 }, { 396, 408, 504, 516, 0.40, 0.15 },
        { 396, 408, 528, 540, -0.07, -0.07 }, { 396, 408, 576, 588, -0.35, -0.35 }, { 408, 420, 84, 96, 1.00, 1.00 }, { 408, 420, 96, 108, 1.00, 1.00 }, { 408, 420, 264, 276, 0.71, 0.70 }, { 408, 420, 276, 288, 0.70, 0.70 },
        { 408, 420, 288, 300, 0.70, 0.70 }, { 408, 420, 300, 312, 0.70, 0.70 }, { 408, 420, 360, 372, 0.54, 0.46 }, { 408, 420, 372, 384, 0.46, 0.45 }, { 408, 420, 384, 396, 0.45, 0.45 }, { 408, 420, 396, 408, 0.45, 0.42 },
        { 408, 420, 504, 516, -0.28, -0.28 }, { 408, 420, 516, 528, -0.28, -0.28 }, { 408, 420, 528, 540, -0.28, -0.26 }, { 408, 420, 576, 588, -0.28, -0.28 }, { 420, 432, 96, 108, 1.00, 1.00 }, { 420, 432, 108, 120, 1.00, 0.99 },
        { 420, 432, 252, 264, 0.73, 0.71 }, { 420, 432, 264, 276, 0.71, 0.70 }, { 420, 432, 300, 312, 0.70, 0.70 }, { 420, 432, 312, 324, 0.70, 0.70 }, { 420, 432, 564, 576, -0.22, -0.22 }, { 420, 432, 576, 588, -0.22, -0.22 },
        { 432, 444, 108, 120, 0.99, 0.99 }, { 432, 444, 240, 252, 0.79, 0.75 }, { 432, 444, 252, 264, 0.75, 0.72 }, { 432, 444, 312, 324, 0.69, 0.68 }, { 432, 444, 564, 576, -0.19, -0.19 }, { 444, 456, 120, 132, 0.98, 0.98 },
        { 444, 456, 228, 240, 0.86, 0.83 }, { 444, 456, 240, 252, 0.82, 0.77 }, { 444, 456, 312, 324, 0.69, 0.68 }, { 444, 456, 564, 576, -0.18, -0.19 }, { 456, 468, 120, 132, 0.98, 0.98 }, { 456, 468, 132, 144, 0.99, 0.99 },
        { 456, 468, 156, 168, 1.00, 1.00 }, { 456, 468, 168, 180, 1.00, 0.99 }, { 456, 468, 216, 228, 0.90, 0.89 }, { 456, 468, 228, 240, 0.88, 0.85 }, { 456, 468, 300, 312, 0.70, 0.70 }, { 456, 468, 312, 324, 0.70, 0.69 },
        { 456, 468, 564, 576, -0.19, -0.20 }, { 468, 480, 132, 144, 0.99, 0.99 }, { 468, 480, 144, 156, 0.99, 1.00 }, { 468, 480, 156, 168, 1.00, 1.00 }, { 468, 480, 168, 180, 1.00, 0.98 }, { 468, 480, 180, 192, 0.97, 0.92 },
        { 468, 480, 192, 204, 0.91, 0.90 }, { 468, 480, 204, 216, 0.90, 0.90 }, { 468, 480, 216, 228, 0.90, 0.89 }, { 468, 480, 300, 312, 0.70, 0.70 }, { 468, 480, 552, 564, -0.16, -0.20 }, { 468, 480, 564, 576, -0.20, -0.20 },
        { 480, 492, 192, 204, 0.91, 0.90 }, { 480, 492, 204, 216, 0.90, 0.90 }, { 480, 492, 276, 288, 0.72, 0.69 }, { 480, 492, 288, 300, 0.69, 0.69 }, { 480, 492, 300, 312, 0.69, 0.68 }, { 480, 492, 504, 516, -0.00, -0.01 },
        { 480, 492, 516, 528, -0.00, -0.00 }, { 480, 492, 528, 540, -0.00, -0.01 }, { 480, 492, 540, 552, -0.01, -0.08 }, { 480, 492, 552, 564, -0.11, -0.18 }, { 492, 504, 192, 204, 0.92, 0.91 }, { 492, 504, 204, 216, 0.91, 0.90 },
        { 492, 504, 216, 228, 0.90, 0.90 }, { 492, 504, 264, 276, 0.80, 0.74 }, { 492, 504, 276, 288, 0.73, 0.69 }, { 492, 504, 444, 456, 0.15, 0.15 }, { 492, 504, 456, 468, 0.14, 0.08 }, { 492, 504, 468, 480, 0.06, -0.01 },
        { 492, 504, 480, 492, -0.02, 0.07 }, { 492, 504, 492, 504, 0.05, 0.02 }, { 492, 504, 504, 516, 0.01, -0.00 }, { 504, 516, 192, 204, 0.95, 0.93 }, { 504, 516, 216, 228, 0.91, 0.90 }, { 504, 516, 252, 264, 0.87, 0.84 },
        { 504, 516, 264, 276, 0.82, 0.76 }, { 504, 516, 324, 336, 0.48, 0.41 }, { 504, 516, 336, 348, 0.39, 0.32 }, { 504, 516, 348, 360, 0.30, 0.26 }, { 504, 516, 360, 372, 0.26, 0.25 }, { 504, 516, 372, 384, 0.25, 0.25 },
        { 504, 516, 384, 396, 0.25, 0.26 }, { 504, 516, 396, 408, 0.26, 0.25 }, { 504, 516, 408, 420, 0.25, 0.21 }, { 504, 516, 420, 432, 0.20, 0.16 }, { 504, 516, 432, 444, 0.16, 0.15 }, { 504, 516, 456, 468, 0.15, 0.10 },
        { 516, 528, 180, 192, 1.00, 0.99 }, { 516, 528, 216, 228, 0.91, 0.90 }, { 516, 528, 228, 240, 0.90, 0.90 }, { 516, 528, 240, 252, 0.90, 0.89 }, { 516, 528, 252, 264, 0.89, 0.85 }, { 516, 528, 324, 336, 0.42, 0.39 },
        { 528, 540, 168, 180, 1.00, 1.00 }, { 528, 540, 180, 192, 1.00, 1.00 }, { 528, 540, 324, 336, 0.38, 0.37 }, { 540, 552, 156, 168, 1.08, 1.02 }, { 540, 552, 168, 180, 1.02, 1.00 }, { 540, 552, 312, 324, 0.37, 0.36 },
        { 552, 564, 144, 156, 1.19, 1.18 }, { 552, 564, 156, 168, 1.17, 1.11 }, { 552, 564, 312, 324, 0.36, 0.35 }, { 564, 576, 144, 156, 1.19, 1.14 }, { 564, 576, 312, 324, 0.37, 0.36 }, { 564, 576, 324, 336, 0.36, 0.38 },
        { 576, 588, 144, 156, 1.29, 1.25 }, { 576, 588, 324, 336, 0.43, 0.49 }, { 576, 588, 336, 348, 0.50, 0.56 }, { 588, 600, 132, 144, 1.40, 1.42 }, { 588, 600, 336, 348, 0.51, 0.38 }, { 588, 600, 348, 360, 0.41, 0.51 },
        { 600, 612, 132, 144, 1.49, 1.50 }, { 600, 612, 144, 156, 1.49, 1.44 }, { 600, 612, 348, 360, 0.54, 0.65 }, { 600, 612, 360, 372, 0.67, 0.60 }, { 612, 624, 144, 156, 1.49, 1.43 }, { 612, 624, 156, 168, 1.39, 1.13 },
        { 612, 624, 168, 180, 1.09, 1.01 }, { 612, 624, 180, 192, 1.00, 1.00 }, { 612, 624, 372, 384, 0.63, 0.67 }, { 624, 636, 372, 384, 0.72, 0.76 }, { 624, 636, 384, 396, 0.77, 0.78 }, { 636, 648, 384, 396, 0.79, 0.80 },
        { 648, 660, 384, 396, 0.79, 0.80 }, { 648, 660, 396, 408, 0.80, 0.78 }, { 660, 672, 396, 408, 0.76, 0.72 }, { 672, 684, 396, 408, 0.70, 0.65 }, { 672, 684, 408, 420, 0.64, 0.61 }, { 684, 696, 420, 432, 0.60, 0.60 },
        { 696, 708, 420, 432, 0.62, 0.61 }, { 708, 720, 420, 432, 0.72, 0.68 }, { 720, 732, 408, 420, 0.94, 0.91 }, { 720, 732, 420, 432, 0.90, 0.85 }, { 732, 744, 408, 420, 1.00, 0.99 }, { 744, 756, 408, 420, 1.00, 1.00 },
        { 756, 768, 420, 432, 1.00, 1.02 }, { 756, 768, 432, 444, 1.03, 1.09 }, { 756, 768, 444, 456, 1.11, 1.14 }, { 768, 780, 444, 456, 1.17, 1.19 }, { 780, 792, 444, 456, 1.19, 1.20 }, { 780, 792, 456, 468, 1.20, 1.20 },
        slope = true, up = { { 498.0, 485.6, 504.5, 457.7 }, { 586.3, 344.3, 608.6, 364.8 }, { 356.8, 554.3, 356.8, 542.2 }, { 376.3, 520.9, 376.3, 501.4 }, { 569.1, 155.7, 600.2, 142.2 }, { 411.2, 401.0, 400.5, 345.3 }, { 313.6, 436.8, 367.0, 439.1 } },
    },
    [281] = {
        { 240, 252, 60, 72, 0.89, 0.65 }, { 240, 252, 72, 84, 0.65, 0.89 }, { 240, 252, 84, 96, 0.90, 0.90 }, { 240, 252, 96, 108, 0.90, 0.89 }, { 240, 252, 108, 120, 0.88, 0.73 }, { 252, 264, 48, 60, 0.89, 0.67 },
        { 252, 264, 60, 72, 0.65, 0.65 }, { 252, 264, 108, 120, 0.65, 0.65 }, { 252, 264, 120, 132, 0.65, 0.65 }, { 252, 264, 132, 144, 0.65, 0.79 }, { 252, 264, 144, 156, 0.79, 0.78 }, { 252, 264, 516, 528, 0.50, 0.50 },
        { 264, 276, 36, 48, 0.90, 0.69 }, { 264, 276, 48, 60, 0.65, 0.89 }, { 264, 276, 144, 156, 0.75, 0.65 }, { 264, 276, 156, 168, 0.65, 0.65 }, { 264, 276, 168, 180, 0.67, 0.66 }, { 264, 276, 180, 192, 0.65, 0.65 },
        { 264, 276, 192, 204, 0.65, 0.77 }, { 264, 276, 516, 528, 0.51, 0.51 }, { 276, 288, 36, 48, 0.90, 0.90 }, { 276, 288, 192, 204, 0.65, 0.65 }, { 276, 288, 204, 216, 0.65, 0.65 }, { 276, 288, 216, 228, 0.65, 0.65 },
        { 276, 288, 228, 240, 0.65, 0.65 }, { 276, 288, 240, 252, 0.65, -0.22 }, { 276, 288, 252, 264, -0.87, -0.90 }, { 276, 288, 516, 528, 0.57, 0.56 }, { 288, 300, 36, 48, 0.90, 0.90 }, { 288, 300, 252, 264, -0.87, -0.90 },
        { 288, 300, 264, 276, -0.90, -0.90 }, { 288, 300, 276, 288, -0.90, -0.90 }, { 288, 300, 288, 300, -0.90, -0.90 }, { 288, 300, 300, 312, -0.90, -0.90 }, { 288, 300, 312, 324, -0.90, -0.52 }, { 288, 300, 516, 528, 0.60, 0.60 },
        { 300, 312, 324, 336, -0.48, -0.64 }, { 300, 312, 336, 348, -0.71, -0.90 }, { 300, 312, 348, 360, -0.90, -0.90 }, { 300, 312, 360, 372, -0.90, -0.90 }, { 300, 312, 372, 384, -0.90, -0.90 }, { 300, 312, 384, 396, -0.90, -0.90 },
        { 300, 312, 516, 528, 0.60, 0.60 }, { 312, 324, 384, 396, -0.90, -0.90 }, { 312, 324, 396, 408, -0.90, -0.90 }, { 312, 324, 516, 528, 0.62, 0.62 }, { 324, 336, 396, 408, -0.46, -0.80 }, { 324, 336, 516, 528, -0.79, 0.72 },
        { 336, 348, 384, 396, -0.23, -0.36 }, { 336, 348, 396, 408, -0.35, -0.20 }, { 336, 348, 516, 528, -0.95, 0.75 }, { 348, 360, 384, 396, 0.32, -0.14 }, { 348, 360, 516, 528, -0.95, 0.75 }, { 348, 360, 528, 540, 0.75, 0.74 },
        { 360, 372, 360, 372, 1.09, 0.95 }, { 360, 372, 372, 384, 0.93, 1.08 }, { 360, 372, 384, 396, 1.09, 0.84 }, { 360, 372, 396, 408, 0.79, 0.86 }, { 360, 372, 528, 540, 0.76, 0.75 }, { 372, 384, 348, 360, 1.08, 1.18 },
        { 372, 384, 360, 372, 1.18, 0.99 }, { 372, 384, 384, 396, 0.08, 0.41 }, { 372, 384, 396, 408, 0.70, 1.05 }, { 372, 384, 408, 420, 1.03, 0.78 }, { 372, 384, 528, 540, 0.83, 0.80 }, { 384, 396, 348, 360, 0.98, 0.99 },
        { 384, 396, 384, 396, 0.15, 0.27 }, { 384, 396, 408, 420, 0.35, 0.47 }, { 384, 396, 420, 432, 0.52, 0.71 }, { 384, 396, 516, 528, 0.21, 0.85 }, { 384, 396, 528, 540, 0.85, -0.94 }, { 396, 408, 324, 336, 1.36, 1.26 },
        { 396, 408, 336, 348, 1.22, 0.95 }, { 396, 408, 348, 360, 0.90, 0.72 }, { 396, 408, 384, 396, 0.40, 0.26 }, { 396, 408, 396, 408, 0.18, -0.06 }, { 396, 408, 408, 420, -0.06, 0.52 }, { 396, 408, 420, 432, 0.71, 0.95 },
        { 396, 408, 516, 528, 0.81, 0.66 }, { 396, 408, 528, 540, -0.42, -0.95 }, { 396, 408, 540, 552, -0.95, -0.95 }, { 408, 420, 312, 324, 1.35, 1.39 }, { 408, 420, 324, 336, 1.39, 1.32 }, { 408, 420, 384, 396, 0.54, 0.51 },
        { 408, 420, 396, 408, 0.42, 0.07 }, { 408, 420, 408, 420, 0.08, 0.57 }, { 408, 420, 420, 432, 0.69, 0.91 }, { 408, 420, 432, 444, 0.90, 0.83 }, { 408, 420, 504, 516, 0.79, 0.73 }, { 408, 420, 516, 528, 0.71, -0.95 },
        { 408, 420, 540, 552, -0.95, -0.95 }, { 420, 432, 372, 384, 0.52, 0.56 }, { 420, 432, 384, 396, 0.57, 0.32 }, { 420, 432, 396, 408, 0.19, -0.04 }, { 420, 432, 432, 444, 0.71, 0.87 }, { 420, 432, 444, 456, 0.89, 0.92 },
        { 420, 432, 492, 504, 0.87, 0.88 }, { 420, 432, 504, 516, 0.87, 0.76 }, { 432, 444, 360, 372, 0.54, 0.42 }, { 432, 444, 372, 384, 0.42, 0.46 }, { 432, 444, 396, 408, 0.26, 0.19 }, { 432, 444, 444, 456, 0.91, 0.94 },
        { 432, 444, 492, 504, 0.88, 0.89 }, { 444, 456, 336, 348, 0.51, 0.53 }, { 444, 456, 348, 360, 0.54, 0.55 }, { 444, 456, 372, 384, 0.35, 0.19 }, { 444, 456, 384, 396, 0.16, -0.01 }, { 444, 456, 396, 408, 0.02, 0.31 },
        { 444, 456, 444, 456, 0.82, 0.84 }, { 444, 456, 480, 492, 0.86, 0.84 }, { 444, 456, 492, 504, 0.83, 0.81 }, { 456, 468, 336, 348, 0.50, 0.51 }, { 456, 468, 420, 432, 0.58, 0.62 }, { 456, 468, 432, 444, 0.64, 0.81 },
        { 456, 468, 444, 456, 0.83, 0.84 }, { 456, 468, 456, 468, 0.83, 0.86 }, { 456, 468, 468, 480, 0.87, 0.89 }, { 456, 468, 480, 492, 0.89, 0.83 }, { 468, 480, 336, 348, 0.48, 0.47 }, { 468, 480, 420, 432, 0.60, 0.60 },
        { 468, 480, 432, 444, 0.60, 0.59 }, { 480, 492, 336, 348, 0.45, 0.45 }, { 480, 492, 384, 396, 0.29, 0.31 }, { 480, 492, 396, 408, 0.33, 0.43 }, { 480, 492, 432, 444, 0.52, 0.37 }, { 480, 492, 444, 456, 0.35, 0.31 },
        { 492, 504, 336, 348, 0.45, 0.44 }, { 492, 504, 372, 384, 0.28, 0.20 }, { 492, 504, 384, 396, 0.19, 0.18 }, { 492, 504, 396, 408, 0.19, 0.28 }, { 492, 504, 408, 420, 0.30, 0.39 }, { 492, 504, 432, 444, 0.34, 0.23 },
        { 492, 504, 444, 456, 0.22, 0.18 }, { 504, 516, 336, 348, 0.42, 0.40 }, { 504, 516, 384, 396, 0.11, 0.11 }, { 504, 516, 408, 420, 0.18, 0.26 }, { 504, 516, 420, 432, 0.27, 0.22 }, { 504, 516, 432, 444, 0.20, 0.06 },
        { 516, 528, 336, 348, 0.35, 0.32 }, { 516, 528, 348, 360, 0.32, 0.30 }, { 516, 528, 384, 396, 0.12, 0.11 }, { 528, 540, 348, 360, 0.30, 0.30 }, { 528, 540, 360, 372, 0.30, 0.29 }, { 528, 540, 372, 384, 0.28, 0.20 },
        { 528, 540, 384, 396, 0.19, 0.16 },
        slope = true, up = { { 455.4, 396.7, 453.3, 373.9 }, { 408.8, 404.2, 406.7, 425.2 }, { 380.2, 360.1, 401.2, 339.1 }, { 471.8, 339.9, 446.6, 355.9 }, { 484.4, 448.4, 473.5, 426.1 } },
    },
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
-- 모형 그림 한 장과 그 위의 점 (단독 지도 애드온의 창이 써요)
function ns.ModelArt(f) local m = MODEL[f]; return m and (m.big or m.stack) end
function ns.ModelXY(f, g, x, y) return g[4] * x + g[5] * y + g[6], g[7] * x + g[8] * y + g[9] - (HILL[f] and g[10] and HillAt(f, x, y) * g[10] or 0) end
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
function ns.DungeonSpot(key) if S.key == key and S.track and S.at then local f, x, y = SpotAt(S.track, S.at); if f then return f, x / MAP_W, y / MAP_H, S.room end end end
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
-- 쉬운 안내 (2027-01-01 「작은 지도 + 글」 3안): 작은 지도엔 지금 갈 길만 크게 · 밑에 할 일을 순서대로
--   큰 지도는 그대로 전체 · LeelMapDB.doverEasy = false 면 예전처럼 층 전체
ns.EASYKIND = {          -- 종류 = { 오르기, 내리기, 그냥 } · %s = 이름
    stair = { "계단 올라가기", "계단 내려가기", "계단 지나가기", "Go up the stairs", "Go down the stairs", "Take the stairs" },
    ramp = { "오르막 올라가기", "내리막 내려가기", "비탈길 지나가기", "Go up the ramp", "Go down the ramp", "Follow the ramp" },
    lift = { "승강기로 올라가기", "승강기로 내려가기", "승강기 타기", "Ride the elevator up", "Ride the elevator down", "Ride the elevator" },
    door = { "문으로 들어가기", "문으로 들어가기", "문으로 들어가기", "Go through the door", "Go through the door", "Go through the door" },
    water = { "물길로 올라가기", "물길로 내려가기", "물길로 지나가기", "Swim up", "Swim down", "Swim through" },
    jump = { "뛰어내리기", "뛰어내리기", "뛰어내리기", "Jump down", "Jump down", "Jump down" },
    bridge = { "다리 건너기", "다리 건너기", "다리 건너기", "Cross the bridge", "Cross the bridge", "Cross the bridge" },
    fly = { "구멍 위로 날아오르기", "구멍으로 날아 내려가기", "날아서 지나가기", "Fly up the hole", "Fly down the hole", "Fly across" },
    portal = { "차원문 타기", "차원문 타기", "차원문 타기", "Take the portal", "Take the portal", "Take the portal" },
}
function ns.EasyWay(route, a, b)          -- 오르막 1 · 내리막 -1 · 모름 0
    for _, l in ipairs(route.links or {}) do
        if l[1] == a[1] and l[4] == b[1] and math.abs(l[2] - a[2]) < 0.03 and math.abs(l[3] - a[3]) < 0.04 then return l[5] == "^" and 1 or l[5] == "v" and -1 or 0 end
    end
    return 0
end
function ns.EasyText(s)
    local e = ns.EASYKIND[s.kind] or ns.EASYKIND.stair
    local w = s.way > 0 and 1 or s.way < 0 and 2 or 3
    if s.ko then return Pick(s.ko, s.en) end
    if s.kind == "jump" and s.name and s.name:find("뛰어", 1, true) then return Pick(s.name, s.nameEn) end
    if IsKo() then
        if (s.n or 1) > 1 then return (e[w]:gsub("^(%S+) ", "%1 " .. s.n .. "번 ")) end
        if s.name then
            if s.kind == "bridge" then return e[w] end
            if s.kind == "fly" then return e[w] end
            if s.kind == "jump" then return s.name .. "으로 " .. e[w] end
            return s.name .. " · " .. e[w]
        end
        return e[w]
    end
    return e[w + 3] .. ((s.n or 1) > 1 and " x" .. s.n or s.nameEn and " (" .. s.nameEn .. ")" or "")
end
-- 아래층을 지금 층 그림에 같이 그려 둔 자리: 두 층으로 나누지 않고 한 그림에서 화살표로 · [던전] = { { 위층, 아래층, u, v, 글, 영어 } }
ns.EASYFLAT = { lowerblackrock = { { 253, 250, 0.479, 0.5165, "왼쪽으로 꺾어 턱 끝에서 맨 아래로", "Turn left, drop off the end to the bottom" }, { 251, 250, 0.5255, 0.669, "벽 끝에서 한 번 더 뛰어내리기", "Off the wall, drop again" } } }
ns.EASYNAME = { lowerblackrock = { { 253, 0.4560, 0.4880, "용암", "Lava", 1 }, { 253, 0.4975, 0.4880, "맨 아래층", "Bottom floor" }, { 253, 0.4335, 0.6360, "바위", "Rock" }, { 253, 0.4440, 0.5850, "오우거", "Ogres", 1 }, { 251, 0.6180, 0.7420, "거미 구덩이", "Spider pit", 1 }, { 251, 0.5440, 0.6560, "촛불", "Candles" }, { 254, 0.3905, 0.6320, "나무 다리", "Bridge" },
    { 255, 0.5690, 0.6130, "무너진 돌", "Rubble", 1 }, { 255, 0.5960, 0.5800, "돌 비탈", "Stone ramp" } } }
function ns.EasyFlat(key, m)
    for _, q in ipairs(ns.EASYFLAT[key] or {}) do
        if m.f == q[1] and m.f2 == q[2] and math.abs(m.x / MAP_W - q[3]) < 0.006 and math.abs(m.y / MAP_H - q[4]) < 0.006 then
            m.flat, m.fall, m.ko, m.en, m.kind, m.to = true, true, q[5], q[6], "jump", { m.x2 / MAP_W, m.y2 / MAP_H }
        end
    end
end
-- 떨어진 시간 재기: 내려서는 순간 어느 자리인지 확실히 알아요
ns.fallF = CreateFrame("Frame")
ns.fallF:SetScript("OnUpdate", function(f, el)
    if not f.on or fake then return end
    local ok, v = pcall(IsFalling)
    if not ok or Secret(v) then f.t = nil return end
    if v then f.t = (f.t or 0) + el elseif f.t then f.last = f.t > 0.85 and f.t or f.last; f.t = nil end
end)
function ns.FallStep(key, plan)          -- 떨어져 내려섰으면: 그 뛰는 자리의 아래로
    local f = ns.fallF
    f.on = ns.EASYFLAT[key] and plan.tgt and S.track and true or false
    local d = f.last; f.last = nil
    if not (f.on and d) then return end
    local at, hit = S.at or 0, nil
    local rm = DX.RoomHere(key)
    local top = rm and rm.max and Nearest(S.track, rm.max[1], rm.max[2] * MAP_W, rm.max[3] * MAP_H, 12)          -- 방 이름이 안 바뀌었으면 그 너머의 뛰는 자리는 아니에요
    for _, m in ipairs(ns.EasyMarks(key, plan)) do if m.fall and not (top and m.at > top + 1) then
        local gap = f.was and f.tr == S.track and m.at - f.was
        if gap and gap > 0.1 and gap < 75 then hit = m; break end          -- 방금 한 번 뛰었으면 그다음 자리
        if not hit and math.abs(m.at - at) < 45 and not (gap and gap <= 0.1) then hit = m end          -- 가까운 것 가운데 먼저 뛰는 곳
    end end
    if not hit then return end
    f.was, f.tr = hit.at, S.track
    local to = hit.i and S.track[hit.i + 1][4] + 0.5 or Nearest(S.track, hit.f, hit.to[1] * MAP_W, hit.to[2] * MAP_H, 10)
    if to then S.at, S.wx = math.max(hit.at + 1, to), nil; SW.at = S.at end
end
-- 길의 점이 드문 곧은 구간: 점 사이 선 위에서 가장 가까운 자리
function ns.NearLine(track, floor, x, y, reach)
    local best, bd
    for i = 1, #track - 1 do
        local a, b = track[i], track[i + 1]
        if a[1] == floor and b[1] == floor and b[4] > a[4] then
            local dx, dy = b[2] - a[2], b[3] - a[3]
            local t = math.max(0, math.min(1, ((x - a[2]) * dx + (y - a[3]) * dy) / (dx * dx + dy * dy)))
            local d = (a[2] + dx * t - x) ^ 2 + (a[3] + dy * t - y) ^ 2
            if not bd or d < bd then best, bd = a[4] + (b[4] - a[4]) * t, d end
        end
    end
    if best and math.sqrt(bd) * YardsPerPx(floor) <= reach then return best end
end
-- 길 위의 할 일 자리 모두 (층 바뀜 · 뛰어내리기 · 눈에 띄는 곳): 길이 바뀔 때만 다시 세요
function ns.EasyMarks(key, plan)
    local tr = S.track
    if ns.easyFor == tr and ns.easyTgt == plan.tgt then return ns.easyMk end
    local L = {}
    for i = 1, #tr - 1 do
        local a, b = tr[i], tr[i + 1]
        if a[1] ~= b[1] then
            local p, q = { a[1], a[2] / MAP_W, a[3] / MAP_H }, { b[1], b[2] / MAP_W, b[3] / MAP_H }
            local kind, ko, en = ns.GateKind(p, q)
            local plain = ns.GateKindName(kind)
            L[#L + 1] = { kind = kind, way = ns.EasyWay(plan.route, p, q), name = ko ~= plain and ko or nil, nameEn = ko ~= plain and en or nil, at = a[4], f = a[1], x = a[2], y = a[3], f2 = b[1], x2 = b[2], y2 = b[3], i = i }
            ns.EasyFlat(key, L[#L])
        end
    end
    local wy = ns.WayOf(key)
    for _, s in ipairs(ns.DungeonSpots[key] or {}) do
        local q = s.step and (not s.only or wy and wy.id == s.only) and not (s.no and wy and wy.id == s.no) and (not s.tgt or s.tgt == plan.tgt[6] or type(s.tgt) == "table" and s.tgt[plan.tgt[6]]) and (Nearest(tr, s[1], s[2] * MAP_W, s[3] * MAP_H, 10) or ns.NearLine(tr, s[1], s[2] * MAP_W, s[3] * MAP_H, 8))
        if q then L[#L + 1] = { kind = s.step, way = -1, ko = s[4], en = s[5], at = q, f = s[1], x = s[2] * MAP_W, y = s[3] * MAP_H, to = s.to, fall = s.fall, aside = s.aside } end
    end
    table.sort(L, function(p, q) return p.at < q.at end)
    ns.easyFor, ns.easyTgt, ns.easyMk = tr, plan.tgt, L
    return L
end
-- 지금 자리부터 우두머리까지 할 일: { kind, way, n, d = 남은 야드, at = 길 위 자리, f, x, y }
function ns.EasySteps(key, plan, at, goal)
    local tr, out = S.track, {}
    for _, m in ipairs(ns.EasyMarks(key, plan)) do
        if m.at >= at - (m.f2 and 0.2 or 2) and m.at <= goal + 1 then
            local p = out[#out]
            if p and p.kind == m.kind and p.way == m.way and not (p.name or m.name or p.ko or m.ko) and (m.kind ~= "door" or m.at - (p.last or p.at or m.at) < 100) then p.n, p.last = (p.n or 1) + 1, m.at
            else
                local s = {}; for k, v in pairs(m) do s[k] = v end
                s.d = math.max(0, m.at - at); out[#out + 1] = s
            end
        end
    end
    -- 첫 할 일까지 멀고, 이미 걸어온 길을 되짚으면: 되돌아가기
    local d0 = out[1] and out[1].d or goal - at
    if d0 > 25 then
        local hit, all = 0, 0
        for q = at + 10, math.min(at + 50, at + d0), 8 do
            local f, x, y = SpotAt(tr, q)
            local k, near = YardsPerPx(f), false
            local function Try(px, py, qx, qy)
                local dx, dy = qx - px, qy - py
                local l2 = dx * dx + dy * dy
                local t = l2 > 0 and math.max(0, math.min(1, ((x - px) * dx + (y - py) * dy) / l2)) or 0
                if math.sqrt((x - px - dx * t) ^ 2 + (y - py - dy * t) ^ 2) * k < 9 then near = true end
            end
            for _, lg in ipairs(plan.legs) do if lg.st == "walked" and lg.floor == f then
                for j = 1, #lg.pts - 3, 2 do Try(lg.pts[j] * MAP_W, lg.pts[j + 1] * MAP_H, lg.pts[j + 2] * MAP_W, lg.pts[j + 3] * MAP_H) end
            end end
            all = all + 1; if near then hit = hit + 1 end
        end
        if all > 1 and hit >= all * 0.7 then table.insert(out, 1, { kind = "go", back = true, way = 0, d = d0, ko = "왔던 길로 되돌아가기", en = "Go back the way you came" }) end
    end
    if #out == 0 then out[1] = { kind = "go", back = true, way = 0, d = goal - at, ko = "길 따라 쭉 가기", en = "Keep following the path" } end
    local no = 0
    for _, s in ipairs(out) do if not s.back then no = no + 1; s.no = no end end
    return out
end
-- 던전 지도 창의 「미리 가보기」: 고른 길을 처음부터 끝까지 걸을 점과 할 일 (진짜 기록 · 지금 자리는 그대로 둬요)
--   점 = { 층, x, y, 야드, 몇 번째 우두머리 } · 할 일 = { 야드, 글, 우두머리면 그 줄 }
function ns.WalkPlan(key)
    if not (byKey[key] and ns.RouteOf(key)) then return end
    local kf, kS = fake, {}
    for _, k in ipairs({ "track", "total", "tgt", "plan", "at", "door" }) do kS[k] = S[k] end
    local me, pts, todo, base = { key = key, done = {}, kt = {}, t0 = 0 }, {}, {}, 0
    fake = me
    local ok, err = pcall(function()
        for n = 1, 40 do
            local plan = Plan(key)
            if not (plan and plan.tgt) then break end
            local wy, skip = ns.WayOf(key), nil          -- 이 길에서 안 잡는 우두머리는 미리 보기에서도 빼요
            if wy and wy.keep then skip = true; for _, k in ipairs(wy.keep) do if k == plan.tgt[6] then skip = nil end end end
            local tr, total = Track(plan)
            if skip then tr, total = {}, 0 end
            if #tr > 1 then
                S.track, S.total, S.tgt, S.plan, S.at, S.door = tr, total, plan.tgt, plan, 0, nil
                for _, q in ipairs(tr) do pts[#pts + 1] = { q[1], q[2], q[3], base + q[4], n } end
                local got, l = pcall(ns.EasySteps, key, plan, 0, total)
                for _, q in ipairs(got and l or {}) do if not q.back then todo[#todo + 1] = { base + q.d, ns.EasyText(q) } end end
            end
            base = base + total
            if not skip then todo[#todo + 1] = { base, Pick(plan.tgt[5], plan.tgt[6]), plan.tgt } end
            local e = plan.tgt[9]; me.done[(e and e[1]) or ("s:" .. plan.tgt[5])] = true; me.lastEnc = e and e[1]
        end
    end)
    fake = kf
    for _, k in ipairs({ "track", "total", "tgt", "plan", "at", "door" }) do S[k] = kS[k] end
    ns.easyFor = nil
    if not ok or #pts < 2 then return nil, err end
    return pts, todo, base
end
function ns.EasyHide(v)
    for _, k in ipairs({ "easyArt", "easyArt2", "easyBack" }) do if v[k] then v[k]:Hide() end end
    for _, r in ipairs(v.easyRow or {}) do r:Hide() end
    for _, t in ipairs(v.easyLb or {}) do t:Hide() end
end
-- 번호 동그라미 (지도 위 · 아래 글줄이 같은 번호)
function ns.EasyBadge(f, no, z, col)
    f:SetSize(z, z)
    f.rim:SetVertexColor(col[1], col[2], col[3], 1); f.bg:SetVertexColor(0.08, 0.07, 0.09, 1)
    f.fs:SetFont(NUM, math.floor(z * 0.62), ""); f.fs:SetText(tostring(no)); f.fs:SetTextColor(col[1], col[2], col[3]); f.fs:Show()
end
function ns.EasyPaint(v, key, plan, floor)
    if DB().doverEasy == false or not (plan.tgt and S.track and (S.total or 0) > 0) or DB().doverMe == false or ns.TribOn and ns.TribOn(key) then return end
    local md = ModelOf(floor)
    local at, goal = S.at or 0, S.door == "all" and plan.goal or S.total
    if not md or not goal or at > goal + 200 then return end
    if at > goal - 2 then at = math.max(0, goal - 12) end          -- 우두머리 자리를 조금 지난 걸로 짐작되면: 그 앞으로 그려요
    if SpotAt(S.track, at) ~= floor then          -- 막 층을 넘은 자리면 그 층 첫 점으로 · 층을 직접 넘겨 보는 중이면 예전 그림
        if S.manual then return end
        local hit
        for _, q in ipairs(S.track) do if q[1] == floor and q[4] >= at - 3 and q[4] <= at + 15 then hit = q[4] + 0.5; break end end
        if not hit then return end
        at = hit
    end
    local tr = S.track
    -- 이 층에서 지금 이어지는 구간 [a0, a1]
    local i0
    for i = 1, #tr - 1 do if tr[i][1] == tr[i + 1][1] and tr[i + 1][4] >= at and tr[i + 1][4] > tr[i][4] then i0 = i; break end end
    if not i0 then return end
    local i, j = i0, i0 + 1
    while i > 1 and tr[i - 1][1] == floor and tr[i - 1][4] <= tr[i][4] do i = i - 1 end
    while j < #tr and tr[j + 1][1] == floor and tr[j][4] < goal - 0.5 do j = j + 1 end
    local a0, a1 = tr[i][4], math.min(goal, tr[j][4])
    -- 길 위 [p, q] 를 6야드마다 점으로: { 지도 x, y, 길 위 자리 }
    local function Cut(f, p, q, s, e)
        local L = {}
        for w = s, e - 1 do
            local a, b = tr[w], tr[w + 1]
            if a[1] == f and b[1] == f and b[4] > a[4] and b[4] >= p and a[4] <= q then
                local lo, hi = math.max(p, a[4]), math.min(q, b[4])
                local n = math.max(1, math.ceil((hi - lo) / 6))
                for c = #L == 0 and 0 or 1, n do
                    local yd = lo + (hi - lo) * c / n
                    local t = (yd - a[4]) / (b[4] - a[4])
                    L[#L + 1] = { a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, yd }
                end
            end
        end
        return L
    end
    -- 지도 점 → 그림 점 (비탈은 높이만큼 위로)
    local function Im(f, g)
        local up = HILL[f] and g[10]
        return function(x, y) return g[4] * x + g[5] * y + g[6], g[7] * x + g[8] * y + g[9] - (up and HillAt(f, x, y) * up or 0) end
    end
    local function Box(L, I)
        local lx, hx, ly, hy = 1e9, -1e9, 1e9, -1e9
        for _, p in ipairs(L) do local x, y = I(p[1], p[2]); lx, hx, ly, hy = math.min(lx, x), math.max(hx, x), math.min(ly, y), math.max(hy, y) end
        return lx, hx, ly, hy
    end
    local steps = ns.EasySteps(key, plan, at, goal)
    local marks = ns.EasyMarks(key, plan)
    local W, RH = 300, 24
    -- 곧 층이 바뀌나 (30야드 안 · 한번 켜지면 45야드까지): 두 층을 쌓아서
    local gate
    for _, m in ipairs(marks) do if m.f2 and m.at >= at - 2 then
        local o = m.i < #tr and ModelOf(m.f2)
        if m.kind == "jump" and not m.flat and m.f == floor and m.at <= goal and m.at - at <= (S.easyGate == m.at and 45 or 30) and md.stack and o and o.stack then gate = m end
        break
    end end
    S.easyGate = gate and gate.at or nil
    local lays = {}          -- { 층, 그림, 배율, 그림 가운데 x y, 화면 창 가운데 y, 창 높이, 점들 }
    local mh
    if gate then
        local e = gate.i + 1
        while e < #tr and tr[e + 1][1] == gate.f2 do e = e + 1 end
        local A, B = Cut(floor, math.max(a0, gate.at - 55), gate.at, i, gate.i), Cut(gate.f2, tr[gate.i + 1][4], math.min(goal, tr[gate.i + 1][4] + 130), gate.i + 1, e)
        if #A < 2 or #B < 2 then gate, S.easyGate = nil, nil
        else
            local g1, g2 = md.stack, ModelOf(gate.f2).stack
            local I1, I2 = Im(floor, g1), Im(gate.f2, g2)
            local u1, u2 = YardsPerPx(floor) / g1[4], YardsPerPx(gate.f2) / g2[4]          -- 그림 한 점 = 몇 야드
            local x1, y1 = I1(gate.x, gate.y); local x2, y2 = I2(gate.x2, gate.y2)
            local l1, r1, t1, b1 = Box(A, I1); local l2, r2, t2, b2 = Box(B, I2)
            local lo, hi = math.min((l1 - x1) * u1, (l2 - x2) * u2), math.max((r1 - x1) * u1, (r2 - x2) * u2)
            local h1, h2 = 92, 126
            mh = h1 + h2
            local K = math.min((W - 56) / math.max(1, hi - lo), (h1 - 40) / math.max(1, (b1 - t1) * u1), (h2 - 44) / math.max(1, (b2 - t2) * u2), 1.7)
            local gx = -(lo + hi) / 2 * K          -- 두 층의 바뀌는 자리를 위아래로 맞춰요
            local down = gate.kind == "jump" or gate.way <= 0
            local ya, yb = (mh - h1) / 2, -(mh - h2) / 2
            lays[1] = { f = floor, g = g1, I = I1, k = K * u1, cx = x1 - gx / (K * u1), cy = (t1 + b1) / 2, y = down and ya or -(mh - h1) / 2, h = h1, L = A }
            lays[2] = { f = gate.f2, g = g2, I = I2, k = K * u2, cx = x2 - gx / (K * u2), cy = (t2 + b2) / 2, y = down and yb or (mh - h2) / 2, h = h2, L = B }
        end
    end
    if not gate then
        -- 지금 할 일 앞뒤만 크게: 한 칸씩 넘어가요 (걸을 때마다 흔들리지 않게)
        local lo, nx = a0, a1
        for _, m in ipairs(marks) do if m.at > a0 + 1 and m.at < a1 - 1 then
            if m.at <= at then lo = m.at elseif nx == a1 then nx = m.at elseif m.at - lo < 110 then nx = m.at; break else break end
        end end
        if nx - lo > 190 then local c = math.floor((at - lo) / 130); lo, nx = lo + c * 130, math.min(nx, lo + c * 130 + 160) end
        local L = Cut(floor, math.max(a0, lo - 14), math.min(a1, nx + 26), i, j)
        if #L < 2 then return end
        local g = md.top
        local I = Im(floor, g)
        local lx, hx, ly, hy = Box(L, I)
        for _, m in ipairs(marks) do if m.to and m.f == floor and m.at >= L[1][3] and m.at <= L[#L][3] + 1 then          -- 내려설 자리까지 보이게
            local x, y = I(m.to[1] * MAP_W, m.to[2] * MAP_H); lx, hx, ly, hy = math.min(lx, x), math.max(hx, x), math.min(ly, y), math.max(hy, y)
        end end
        mh = 190
        local k = math.min((W - 64) / math.max(1, hx - lx), (mh - 60) / math.max(1, hy - ly), 1.9 * YardsPerPx(floor) / g[4], 0.82)
        lays[1] = { f = floor, g = g, I = I, k = k, cx = (lx + hx) / 2, cy = (ly + hy) / 2, y = 0, h = mh, L = L }
    end
    local rows = math.min(#steps, 3)
    local H = mh + rows * RH + 4
    if math.abs(v:GetWidth() - W) > 1 or v.mdH ~= H then v:SetSize(W, H); v.mdH = H end
    Reset(v, false); v.artSig = "easy"
    local oy = (H - mh) / 2
    v.ang, v.stack, v.reach = 0, nil, nil
    v.ups, v.flow, v.stairLb, v.entry, v.easy = {}, {}, nil, nil, true
    for _, t in ipairs(v.names or {}) do t:Hide() end
    -- 뒤에 까는 어두운 바탕 (가장자리는 부드럽게)
    local bk = v.easyBack
    if not bk then bk = v.art:CreateTexture(nil, "BACKGROUND", nil, -8); bk:SetTexture(MEDIA .. "easy_mask"); bk:SetVertexColor(0.02, 0.02, 0.03, 1); v.easyBack = bk end
    bk:SetSize(W + 40, mh + 30); bk:ClearAllPoints(); bk:SetPoint("CENTER", v.art, "CENTER", 0, oy); bk:SetAlpha(0.72); bk:Show()
    v.art:SetAlpha((tonumber(DB().doverAlpha) or 85) / 100)
    local PP = {}
    for n, l in ipairs(lays) do
        local g, k, wy = l.g, l.k, l.y + oy
        local I = l.I
        PP[l.f] = PP[l.f] or function(x, y) local X, Y = I(x, y); return (X - l.cx) * k, (l.cy - Y) * k + wy end
        l.P = PP[l.f]
        local name, mask = n == 1 and "easyArt" or "easyArt2", n == 1 and "easyMask" or "easyMask2"
        local t = v[name]
        if not t then
            t = v.art:CreateTexture(nil, "BACKGROUND", nil, 1 - n); v[name] = t
            if v.art.CreateMaskTexture and t.AddMaskTexture then
                local m = v.art:CreateMaskTexture(); m:SetTexture(MEDIA .. "easy_mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); t:AddMaskTexture(m); v[mask] = m
            end
        end
        local il, ir = math.max(0, l.cx - W / 2 / k), math.min(g[2], l.cx + W / 2 / k)
        local it, ib = math.max(0, l.cy - l.h / 2 / k), math.min(g[3], l.cy + l.h / 2 / k)
        t:SetTexture(MEDIA .. g[1]); t:SetTexCoord(il / g[2], ir / g[2], it / g[3], ib / g[3])
        t:SetSize((ir - il) * k, (ib - it) * k); t:ClearAllPoints(); t:SetPoint("CENTER", v.art, "CENTER", ((il + ir) / 2 - l.cx) * k, (l.cy - (it + ib) / 2) * k + wy)
        -- 바닥은 차분하게 · 가는 길만 빛나게
        if t.SetDesaturation then t:SetDesaturation(0.45) end
        t:SetVertexColor(0.84, 0.84, 0.86, 1); t:Show()
        if v[mask] then v[mask]:SetSize(W, l.h); v[mask]:ClearAllPoints(); v[mask]:SetPoint("CENTER", v.art, "CENTER", 0, wy) end
    end
    if not lays[2] and v.easyArt2 then v.easyArt2:Hide() end
    v.P = lays[1].P
    v.PF = function(f) return PP[f] end
    -- 길
    local lw, left = 5.4, 0
    for _, l in ipairs(lays) do
        for n = 1, #l.L - 1 do
            local a, b = l.L[n], l.L[n + 1]
            local x1, y1 = l.P(a[1], a[2]); local x2, y2 = l.P(b[1], b[2])
            if b[3] <= at then Seg(v, x1, y1, x2, y2, lw * 0.4, GONE, 0.4, 1)
            else
                if a[3] < at then local f = (at - a[3]) / math.max(0.01, b[3] - a[3]); x1, y1 = x1 + (x2 - x1) * f, y1 + (y2 - y1) * f end
                local d = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
                while left < d do Dot(v, "glow", x1 + (x2 - x1) * left / d, y1 + (y2 - y1) * left / d, lw * 5, { 0.24, 0.92, 0.7 }, 0.26, -3); left = left + lw * 0.8 end
                left = left - d
                if d > 0.01 then SegR(v, x1, y1, x2, y2, lw + 2.6, { 0.02, 0.16, 0.13 }, 1, 2); SegR(v, x1, y1, x2, y2, lw * 0.95, MINT, 1, 3); SegR(v, x1, y1, x2, y2, lw * 0.34, CORE, 1, 4) end
            end
        end
    end
    -- 위층과 아래층 사이: 노란 점선
    if gate then
        local x1, y1 = lays[1].P(gate.x, gate.y); local x2, y2 = lays[2].P(gate.x2, gate.y2)
        local d = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
        for q = 0, d - 1, 11 do local e = math.min(d, q + 6.5); Seg(v, x1 + (x2 - x1) * q / d, y1 + (y2 - y1) * q / d, x1 + (x2 - x1) * e / d, y1 + (y2 - y1) * e / d, 3, YEL, 1, 5) end
    end
    -- 뛰는 자리: 내려설 곳까지 노란 화살표
    for _, m in ipairs(marks) do if m.to and m.f == floor and not gate and m.at >= at - 3 and m.at <= lays[1].L[#lays[1].L][3] + 1 then
        local x1, y1 = lays[1].P(m.x, m.y); local x2, y2 = lays[1].P(m.to[1] * MAP_W, m.to[2] * MAP_H)
        local d = math.max(0.1, math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)); local ux, uy = (x2 - x1) / d, (y2 - y1) / d
        if d < 20 then local g = (20 - d) / 2; x1, y1, x2, y2 = x1 - ux * g, y1 - uy * g, x2 + ux * g, y2 + uy * g end
        for w = 1, 2 do
            local c, b, s = w == 1 and { 0.14, 0.09, 0 } or YEL, w == 1 and 8 or 4.5, w == 1 and 5 or 6
            SegR(v, x1, y1, x2 - ux * 2, y2 - uy * 2, b, c, 1, s)
            for _, e in ipairs({ 1, -1 }) do SegR(v, x2, y2, x2 - ux * 8 - uy * 7 * e, y2 - uy * 8 + ux * 7 * e, b, c, 1, s) end
        end
    end end
    local font = FontOf()
    v.easyLb = v.easyLb or {}
    for n = 3, #v.easyLb do v.easyLb[n]:Hide() end
    local nl = 2
    for _, q in ipairs(not gate and ns.EASYNAME[key] or {}) do if q[1] == floor then
        local x, y = lays[1].P(q[2] * MAP_W, q[3] * MAP_H)
        if math.abs(x) < W / 2 - 24 and math.abs(y - oy) < mh / 2 - 10 then
            nl = nl + 1
            local t = v.easyLb[nl]
            if not t then t = v.pins:CreateFontString(nil, "OVERLAY"); v.easyLb[nl] = t end
            t:SetFont(font, 12, "OUTLINE"); t:SetText(Pick(q[4], q[5])); if q[6] then t:SetTextColor(1, 0.66, 0.5) else t:SetTextColor(0.97, 0.9, 0.78) end
            t:ClearAllPoints(); t:SetPoint("CENTER", v.pins, "CENTER", x, y); t:Show()
        end
    end end
    for n = 1, 2 do
        local t = v.easyLb[n]
        if not t then t = v.pins:CreateFontString(nil, "OVERLAY"); v.easyLb[n] = t end
        t:SetShown(gate ~= nil)
        if gate then
            t:SetFont(font, 13, "OUTLINE"); t:SetText(n == 1 and T("지금 여기") or T("떨어지면 여기")); t:SetTextColor(n == 1 and 1 or YEL[1], n == 1 and 0.62 or YEL[2], n == 1 and 0.3 or YEL[3])
            t:ClearAllPoints(); t:SetPoint("TOPRIGHT", v.pins, "CENTER", W / 2 - 6, lays[n].y + oy + lays[n].h / 2 - 6)
        end
    end
    local function In(x, y, l, r) return math.max(-W / 2 + r, math.min(W / 2 - r, x)), math.max(l.y + oy - l.h / 2 + r, math.min(l.y + oy + l.h / 2 - r, y)) end
    -- 할 일 번호
    for _, s in ipairs(steps) do if s.no and s.no <= 3 then
        for _, l in ipairs(lays) do
            if s.f == l.f and s.at >= l.L[1][3] - 3 and s.at <= l.L[#l.L][3] + 1 then
                local f = PinOf(v)
                ns.EasyBadge(f, s.no, 20, YEL)
                local x, y = l.P(s.x, s.y)
                if s.to and s.f == floor and not gate then          -- 뛰는 자리: 번호가 화살표를 안 가리게 옆으로
                    local x2, y2 = l.P(s.to[1] * MAP_W, s.to[2] * MAP_H)
                    if math.abs(x2 - x) > math.abs(y2 - y) then y = y + 18 else x = x - 18 end
                end
                if s.aside then x = x - 22 end
                x, y = In(x, y, l, 12)
                if s.f == floor then local _, mx, my = SpotAt(tr, at); mx, my = l.P(mx, my); if (mx - x) ^ 2 + (my - y) ^ 2 < 324 then y = my + 22 end end
                f:ClearAllPoints(); f:SetPoint("CENTER", v.pins, "CENTER", x, y); f:SetFrameLevel(v.pins:GetFrameLevel() + 3)
                f.name:SetFont(font, 12, "OUTLINE"); f.name:SetText(""); break
            end
        end
    end end
    -- 끝이 우두머리면 번호 + 이름
    local b = plan.tgt
    for _, l in ipairs(lays) do local e = l.L[#l.L]; if l.f == b[2] and e[3] >= goal - 1 and math.sqrt((e[1] - b[3] * MAP_W) ^ 2 + (e[2] - b[4] * MAP_H) ^ 2) * YardsPerPx(l.f) < 80 then
        local f = PinOf(v)
        local x, y = l.P(b[3] * MAP_W, b[4] * MAP_H); x, y = In(x, y, l, 15)
        f:SetSize(25, 25); f:ClearAllPoints(); f:SetPoint("CENTER", v.pins, "CENTER", x, y); f:SetFrameLevel(v.pins:GetFrameLevel() + 4)
        f.rim:SetVertexColor(YEL[1], YEL[2], YEL[3], 1); f.bg:SetVertexColor(0.42, 0.09, 0.2, 1)
        f.fs:SetFont(NUM, 15, ""); f.fs:SetText(ns.WayNo(plan.key, plan.bosses, plan.ni)); f.fs:SetTextColor(1, 1, 1)
        f.name:SetFont(font, 12, "OUTLINE"); f.name:SetText("")
    end end
    -- 할 일 줄: 맨 위 = 지금
    v.easyRow = v.easyRow or {}
    for n = 1, 3 do
        local s, r = steps[n], v.easyRow[n]
        if not r then
            r = CreateFrame("Frame", nil, v.pins); r:EnableMouse(false); v.easyRow[n] = r
            r.rim = r:CreateTexture(nil, "BACKGROUND"); r.rim:SetTexture(MEDIA .. "circle"); r.rim:SetAllPoints()
            r.bg = r:CreateTexture(nil, "BORDER"); r.bg:SetTexture(MEDIA .. "circle"); r.bg:SetPoint("TOPLEFT", 1.5, -1.5); r.bg:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
            r.go = r:CreateTexture(nil, "ARTWORK"); r.go:SetTexture(MEDIA .. "ic_right"); r.go:SetPoint("TOPLEFT", 3, -3); r.go:SetPoint("BOTTOMRIGHT", -3, 3)
            r.fs = r:CreateFontString(nil, "OVERLAY"); r.fs:SetPoint("CENTER", 0, 0)
            r.tx = r:CreateFontString(nil, "OVERLAY"); r.di = r:CreateFontString(nil, "OVERLAY")
        end
        r:SetShown(n <= rows)
        if n <= rows then
            local y = H / 2 - mh - (n - 0.5) * RH - 2
            local now = n == 1
            local col = now and MINT or { 0.86, 0.83, 0.82 }
            ns.EasyBadge(r, s.no or "", now and 19 or 17, now and YEL or { 0.69, 0.66, 0.67 })
            r.rim:SetShown(s.no ~= nil); r.bg:SetShown(s.no ~= nil); r.go:SetShown(s.no == nil); r.go:SetVertexColor(MINT[1], MINT[2], MINT[3], 1)
            r:ClearAllPoints(); r:SetPoint("CENTER", v.pins, "CENTER", -W / 2 + 13, y)
            r.di:SetFont(font, now and 16 or 13, "OUTLINE"); r.di:SetTextColor(col[1], col[2], col[3])
            r.di:SetText((T("%dm")):format(math.max(5, math.floor((s.d or 0) / 5 + 0.5) * 5)))
            r.di:ClearAllPoints(); r.di:SetPoint("RIGHT", v.pins, "CENTER", W / 2 - 4, y)
            local z = now and 17 or 14
            repeat
                r.tx:SetFont(font, z, "OUTLINE"); r.tx:SetText(ns.EasyText(s)); z = z - 1
            until z < 10 or (r.tx:GetStringWidth() or 0) < W - 40 - (r.di:GetStringWidth() or 0)
            r.tx:SetTextColor(col[1], col[2], col[3]); r.tx:ClearAllPoints(); r.tx:SetPoint("LEFT", v.pins, "CENTER", -W / 2 + 28, y)
        end
    end
    -- 진행 카드가 꺼져 있으면 다음 우두머리 · 거리를 밑에
    local on = ns.GuideOn() and DB().dcardFree ~= true
    v.cap:SetFont(font, 15, "OUTLINE"); v.sub:SetFont(font, 13, "OUTLINE")
    v.cap:SetTextColor(YEL[1], YEL[2], YEL[3]); v.sub:SetTextColor(0.93, 0.88, 0.87)
    v.cap:SetText(Pick(b[5], b[6])); v.sub:SetText((T("약 %dm")):format(math.max(10, math.floor(Left() / 10 + 0.5) * 10)))
    v.cap:ClearAllPoints(); v.cap:SetPoint("TOP", v, "BOTTOM", 0, -2); v.sub:ClearAllPoints(); v.sub:SetPoint("TOP", v.cap, "BOTTOM", 0, -3)
    v.cap:SetShown(not on); v.sub:SetShown(not on)
    return true
end
local function Paint(v, key, plan, floor, big)
    v.easy = nil
    if not big and not ns.easyErr then          -- 쉬운 안내에서 오류가 나도 예전 지도는 나오게
        local ok, r = pcall(ns.EasyPaint, v, key, plan, floor)
        if not ok then ns.easyErr = tostring(r); v.easy = nil; Say(T("쉬운 안내에서 오류가 나서 예전 지도로 보여줘요") .. ": " .. ns.easyErr) elseif r then return end
    end
    ns.EasyHide(v)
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
                t:ClearAllPoints(); t:SetPoint("LEFT", v.pins, "CENTER", math.min(W / 2 - 130, (stack.right or 1e9) + (S.key == "gnomeregan" and 82 or 22)), stack[i].y); t:Show()
            end
        end
    end
    -- 계단 · 문: 이어진 두 끝에 종류 그림 (계단 · 승강기 · 뛰어내리기 …) · 큰 지도엔 이름도 (2026-12-31 「그림 + 이름」)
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
        local kind, kko, ken = ns.GateKind(e, o)
        local kname = Pick(kko, ken)
        for n = 1, 3 do
            f.st[n]:SetColorTexture(col[1], col[2], col[3], 1); f.st[n]:SetSize(k, k * n)
            f.st[n]:ClearAllPoints(); f.st[n]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 3.5 + (n - 1) * k, 3.5)
            f.st[n]:SetShown(kind == "stair")
        end
        f.door:SetVertexColor(col[1], col[2], col[3], 1); f.door:SetShown(kind == "door")
        local pic = kind ~= "stair" and kind ~= "door"
        if pic then f.kind:SetTexture(MEDIA .. "fk_" .. (kind == "fly" and "lift" or kind == "bridge" and "ramp" or kind)) end
        f.kind:SetVertexColor(col[1], col[2], col[3], 1); f.kind:SetShown(pic); f.pic = kind; f.no:Hide()
        f.fs:SetFont(font, big and 13 or fs, "OUTLINE"); f.fs:SetText(""); f.fs:Show(); f.fs:ClearAllPoints()
        if big then
            f.fs:SetText(multi and (q.side == 1 and kname or "") or ns.GateName(plan.key, o, kind ~= "stair" and kname)); f.fs:SetTextColor(col[1], col[2], col[3])
            -- 오른쪽 · 왼쪽 · 위 · 아래 중에서 번호와 안 겹치는 자리
            local w, best, bn = (f.fs:GetStringWidth() or 80) + 4, nil, nil
            for i, c in ipairs({ { x + 14, y - 8, x + 14 + w, y + 8, "LEFT", "RIGHT", 4, 0 }, { x - 14 - w, y - 8, x - 14, y + 8, "RIGHT", "LEFT", -4, 0 },
                { x - w / 2, y + 12, x + w / 2, y + 28, "BOTTOM", "TOP", 0, 3 }, { x - w / 2, y - 28, x + w / 2, y - 12, "TOP", "BOTTOM", 0, -3 } }) do
                local n = i * 0.1
                for _, t in ipairs(taken) do if c[1] < t[3] and c[3] > t[1] and c[2] < t[4] and c[4] > t[2] then n = n + 1 end end
                if not bn or n < bn then best, bn = c, n end
            end
            f.fs:SetPoint(best[5], f, best[6], best[7], best[8])
            if multi and (bn >= 1 or q.side ~= 1) then f.fs:SetText("") else taken[#taken + 1] = best end          -- 쌓은 지도: 떠나는 쪽에만 · 자리가 없으면 그림만
        elseif now and not named then
            named = true
            local info = D.floors[o[1]]
            f.fs:SetText(Toward(info.ko, info.en, kname)); f.fs:SetTextColor(MINT[1], MINT[2], MINT[3])
            local hw = (f.fs:GetStringWidth() or 80) / 2 + 4          -- 지도 끝에 걸려 글자가 잘리지 않게 안쪽으로 (첨탑 하층 「호드마르 도시로」)
            local sx = math.max(-W / 2 + hw, math.min(W / 2 - hw, x)) - x
            if hw > W / 2 then sx = -x end
            if y > H / 2 - 40 then f.fs:SetPoint("TOP", f, "BOTTOM", sx, -3) else f.fs:SetPoint("BOTTOM", f, "TOP", sx, 3) end
            v.stairLb = { f.fs, x, y, y > H / 2 - 40 }
        end
    end

    for _, s in ipairs(not shot and ns.DungeonSpots[plan.key] or {}) do
        local P = not s.easy and (big or s[1] == floor) and PF(s[1])
        -- 길에 이미 그림으로 나온 계단이면 점은 빼요
        for _, g in ipairs(P and plan.gates or {}) do for j = 1, 2 do local e = g[j]; if e and e[1] == s[1] and math.abs(e[2] - s[2]) + math.abs(e[3] - s[3]) < 0.03 then P = nil end end end
        local r0 = P and route.main[1]          -- 시작하는 입구는 「입구」 글자가 있으니 점은 빼요
        if r0 and r0[1] == s[1] and math.abs(r0[4][1] - s[2]) + math.abs(r0[4][2] - s[3]) < 0.03 then P = nil end
        if P then
            local f = PinOf(v)
            local x, y = P(s[2] * MAP_W, s[3] * MAP_H)
            local c = s.door and { 0.47, 0.78, 1 } or { 0.86, 0.84, 0.82 }
            local z = big and 9 or 7
            f:SetSize(z, z); f:ClearAllPoints(); f:SetPoint("CENTER", v.pins, "CENTER", x, y)
            f.rim:SetVertexColor(0.1, 0.08, 0.08, 1); f.bg:SetVertexColor(c[1], c[2], c[3], 1)
            f.fs:SetFont(font, 10, ""); f.fs:SetText("")
            f.name:SetFont(font, fs, "OUTLINE"); f.name:SetText(big and Pick(s[4], s[5]) or ""); f.name:SetTextColor(c[1], c[2], c[3])
            f.name:ClearAllPoints(); if s.below then f.name:SetPoint("TOP", f, "BOTTOM", 0, -1) elseif s.above then f.name:SetPoint("BOTTOM", f, "TOP", 0, 1) elseif s.left then f.name:SetPoint("RIGHT", f, "LEFT", -4, 0) else f.name:SetPoint("LEFT", f, "RIGHT", 4, 0) end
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
        ns.FloorList(v, key, floor, font, ONEFLOOR[key] and not shot)
        v.memo = v.memo or v:CreateFontString(nil, "OVERLAY")
        v.memo:SetFont(font, 14, "OUTLINE"); v.memo:SetTextColor(1, 0.76, 0.84); v.memo:SetWidth(W); v.memo:SetJustifyH("CENTER")
        v.memo:SetText(plan.tgt and not shot and Pick(plan.tgt[7] or "", plan.tgt[8]) or "")
        v.memo:ClearAllPoints(); v.memo:SetPoint("TOP", v.sub, "BOTTOM", 0, -4)
    end
end

-- 지금 층만 크게 그리는 던전 (첨탑 하층 · 나락): 큰 지도 왼쪽에 층 이름을 위아래로 (누르면 그 층 보기)
function ns.FloorList(v, key, floor, font, show)
    v.fll = v.fll or {}
    local fl = byKey[key].floors
    local n = show and #fl > 1 and #fl or 0
    for i = n + 1, #v.fll do v.fll[i]:Hide() end
    if v.fllBar then v.fllBar:SetShown(n > 0) end
    if n == 0 then return end
    local x0, step = -v:GetWidth() / 2 - 112, 34
    local top = (n - 1) * step / 2
    if not v.fllBar then v.fllBar = v.pins:CreateTexture(nil, "BACKGROUND"); v.fllBar:SetColorTexture(0.47, 0.44, 0.43, 0.9) end
    v.fllBar:SetSize(2, (n - 1) * step); v.fllBar:ClearAllPoints(); v.fllBar:SetPoint("CENTER", v.pins, "CENTER", x0, 0)
    local mine = S.on and S.track and (S.total or 0) > 0 and SpotAt(S.track, S.at) or nil
    local nxt
    if mine then for _, q in ipairs(S.track) do if q[4] >= (S.at or 0) and q[1] ~= mine then nxt = q[1]; break end end end
    for i = 1, n do
        local f = fl[i]
        local b = v.fll[i]
        if not b then
            b = CreateFrame("Button", nil, v.pins); b:SetSize(150, 28); v.fll[i] = b
            b.rim = b:CreateTexture(nil, "ARTWORK", nil, 0); b.rim:SetTexture(MEDIA .. "circle")
            b.dot = b:CreateTexture(nil, "ARTWORK", nil, 1); b.dot:SetTexture(MEDIA .. "circle"); b.dot:SetPoint("CENTER", b.rim, "CENTER")
            b.tx = b:CreateFontString(nil, "OVERLAY"); b.nx = b:CreateFontString(nil, "OVERLAY"); b.nx:SetPoint("LEFT", b.tx, "RIGHT", 7, 0)
            b:SetScript("OnEnter", function(self) self.tx:SetTextColor(1, 1, 1) end)
            b:SetScript("OnLeave", function(self) local c = self.c; self.tx:SetTextColor(c[1], c[2], c[3]) end)
            b:SetScript("OnClick", function(self) ns.FloorPick(self.f) end)
        end
        local now, me, go = f == floor, f == mine, f == nxt
        b.f, b.c = f, now and MINT or go and YEL or { 0.78, 0.75, 0.74 }
        b:ClearAllPoints(); b:SetPoint("LEFT", v.pins, "CENTER", x0 - 14, (i - 1) * step - top); b:SetFrameLevel(v.pins:GetFrameLevel() + 6)          -- 위층이 위
        local z = me and 20 or 13
        b.rim:SetSize(z, z); b.rim:ClearAllPoints(); b.rim:SetPoint("CENTER", b, "LEFT", 14, 0); b.dot:SetSize(z - 4, z - 4)
        if me then b.rim:SetVertexColor(1, 1, 1, 1); b.dot:SetVertexColor(1, 0.49, 0.08, 1) else b.rim:SetVertexColor(b.c[1], b.c[2], b.c[3], 1); b.dot:SetVertexColor(0.09, 0.08, 0.09, 1) end
        local info = D.floors[f]
        b.tx:SetFont(font, now and 16 or 14, "OUTLINE"); b.tx:SetText((T("%d층")):format(FloorNo(key, f)) .. " " .. Pick(info.ko, info.en)); b.tx:SetTextColor(b.c[1], b.c[2], b.c[3])
        b.tx:ClearAllPoints(); b.tx:SetPoint("LEFT", b.rim, "CENTER", 18, 0)
        b.nx:SetFont(font, 12, "OUTLINE"); b.nx:SetText(go and T("다음") or ""); b.nx:SetTextColor(YEL[1], YEL[2], YEL[3])
        b:Show()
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
    if v.easy then z, r, d = 17, 3, 5.2 elseif not big then z, r, d = 13, 2.4, 4.4 end      -- 작은 지도: 번호 핀보다 살짝 작게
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
        tostring(DB().doverAlpha), tostring(DB().doverModel), tostring(shot), tostring(IsKo()), math.floor((S.at or 0) / 4), tostring(S.on), tostring(DB().doverMe), tostring(DB().doverEasy), tostring(ns.GuideOn()) }, ":")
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
function ns.FloorPick(f)          -- 층 이름을 눌렀을 때: 내 층이면 따라가기로 · 다른 층이면 구경만 (내 자리는 그대로)
    local mine = S.on and S.track and SpotAt(S.track, S.at) or nil
    S.manual = f ~= mine and f or nil
    S.floor, S.manualT = f, GetTime(); sig = nil
    if not failed then pcall(Refresh, 0) end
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

-- 입체 지도가 있는 던전인지 (있으면 게임 지도 위의 예전 길 그림은 안 그려요 · 화면 위 지도를 껐으면 예전 것 그대로)
function ns.DungeonSolid(key)
    local d = key and byKey[key]
    if not d or DB().dover == false then return false end
    for _, f in ipairs(d.floors) do if not MODEL[f] then return false end end
    return true
end
-- 던전 창 · 내 BiS 의 [경로 보기]: 새 지도를 크게
function ns.DungeonSolidOpen(key)
    if WorldMapFrame and WorldMapFrame:IsShown() and ToggleWorldMap and not InCombatLockdown() then ToggleWorldMap() end
    if not (IsInInstance and IsInInstance()) and previewKey ~= key then _G.LeelMap_OverPreview(key) end
    if KeyNow() ~= key then _G.LeelMap_OverPreview(key) return end          -- 다른 던전 안: 안내 말만
    if not failed then pcall(Refresh, 0) end
    if not bigOn then _G.LeelMap_OverBig() end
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
        -- 지도 조각을 겹치는 순서마다 한 장씩 저절로 찍어요 (모든 층) · 이름 없이 치면 아직 입체 지도가 없는 세 곳을 이어서 · 파일 = 게임 폴더의 Screenshots
        local keys, jobs = {}, {}
        if b == "" then keys = { "shadowfang", "wailingcaverns", "ruinsoflordaeron", "hallofthanes" } else keys[1] = FindKey(b) end
        if not keys[1] then Say(T("그런 던전을 못 찾았어요")) return end
        if ns.shotBusy or InCombatLockdown() then return end
        for _, k in ipairs(keys) do for _, f in ipairs(byKey[k].floors) do
            local top = -1
            for _, p in ipairs(D.floors[f] and D.floors[f].mm or D.mini and D.mini[f] or {}) do top = math.max(top, p[14] or 0) end
            if top < 0 and ArtOf(f) then top = 0 end
            for l = 0, top do jobs[#jobs + 1] = { k, f, l } end
        end end
        if #jobs == 0 then return end
        if previewKey then _G.LeelMap_OverPreview(nil) end
        _G.LeelMap_OverPreview(keys[1]); ShotMode(true); bigOn = true; ns.shotBusy = true
        local get, set = C_CVar and C_CVar.GetCVar or GetCVar, C_CVar and C_CVar.SetCVar or SetCVar
        local okf, was = pcall(get, "screenshotFormat"); pcall(set, "screenshotFormat", "png")
        Say((T("층별 그림 찍기: %d장 · %d초쯤 그대로 두세요")):format(#jobs, #jobs * 3 + 4))
        local i, on = 1, nil
        local function Next()
            local q = jobs[i]
            if not q or not shot then
                ns.shotLayer, ns.shotBusy = nil, nil
                if okf and was then pcall(set, "screenshotFormat", was) end
                if shot then ShotMode(false) end
                bigOn = false; previewKey, fake = nil, nil; Hide(); Say(T("층별 그림 찍기: 다 찍었어요")) return
            end
            if q[1] ~= on then
                if on then _G.LeelMap_OverPreview(nil); _G.LeelMap_OverPreview(q[1]); ShotMode(true); bigOn = true end
                on = q[1]; ns.DungeonOverRefresh()
            end
            S.manual, S.floor, S.manualT = q[2], q[2], GetTime()
            ns.shotLayer = q[3]; ns.DungeonOverRefresh(); i = i + 1
            C_Timer.After(1.8, function() pcall(Screenshot) end); C_Timer.After(3, Next)
        end
        ns.DungeonOverRefresh()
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
    elseif a == "쉬운" or a == "easy" then if DB().doverEasy == false then DB().doverEasy = nil else DB().doverEasy = false end; sig = nil; Say(DB().doverEasy == false and T("쉬운 안내: 꺼짐 (층 전체 지도)") or T("쉬운 안내: 켜짐"))
    elseif a == "모형" or a == "model" then if DB().doverModel == false then DB().doverModel = nil else DB().doverModel = false end; sig = nil; Say(DB().doverModel == false and T("모형 지도: 꺼짐 (평평하게)") or T("모형 지도: 켜짐"))
    elseif a == "끄기" or a == "off" then DB().dover = false; Hide(); Say(T("던전 전체 지도: 꺼짐"))
    elseif a == "켜기" or a == "on" then DB().dover = nil; failed = nil; sig = nil; Say(T("던전 전체 지도: 켜짐"))
    else Say(T("/르엘던전지도 크게 · 다음층 · 이전층 · 옮기기 · 처음으로 · 보기 (던전 이름) · 켜기 · 끄기 · 상태")) end
end

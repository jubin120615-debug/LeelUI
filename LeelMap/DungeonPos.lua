-- LeelMap / DungeonPos.lua
-- 던전 안 내 위치: 층의 세계 좌표 사각형 · 비행 조련사 위치
-- 출처: Forever Dungeon Routes 1.4.0 (Checkov23, MIT) Data/Floors.lua · Pictures.lua · TaxiNodes.lua
local _, ns = ...
local D = ns.DungeonData
-- [층] = { minX, minY, maxX, maxY } (x 북쪽 · y 서쪽) 또는 { f = {a,b,c,d,e,f} } (그림 지도: u = a*x+b*y+c, v = d*x+e*y+f)
D.world = {
  [162]={2886.61,-3734.1,3615.83,-2640.27},
  [163]={2886.61,-4234.1,3615.83,-3140.27},
  [164]={2336,-3787,3136,-2587},
  [165]={2336.61,-4287.35,3136.83,-3087.02},
  [166]={2311.34,-4400.09,3691.22,-2330.28},
  [167]={3379.25,-5522.29,3816.54,-4866.35},
  [213]={-452.95,-285.99,39.62,452.87},
  [219]={1129.17,241.67,2052.08,1625},
  [220]={-718.52,-252.27,-255.17,442.76},
  [220001]={-718.52,-252.27,-255.17,442.76}, [220003]={-718.52,-252.27,-255.17,442.76},          -- 가라앉은 사원: 같은 자리에 겹친 위층 · 아래층
  [221]={-677.15,-381.3,-87.67,502.92},
  [222]={-927.15,-581.3,-337.67,302.92},
  [223]={-877.15,-281.3,-687.67,2.93},
  [225]={-31.47,-188.33,220.63,189.82},
  [226]={-694,-277.77,-180.89,491.9},
  [227]={-714,-77.77,-200.89,691.9},
  [228]={-967.33,-127.77,-387.55,741.9},
  [229]={-937.33,73,-357.55,942.67},
  [230]={-391.47,-248.55,204.31,645.12},
  [231]={-57.77,52.55,270.61,545.12},
  [232]={459.86,-1395.56,1303.06,-130.76},
  [233]={-12560.42,-2570.83,-11308.33,-693.75},
  [235]={200,-387.5,1050,887.5},
  [236]={-150,125,200,650},
  [237]={-150,231.25,175,718.75},
  [238]={-250,325,250,1075},
  [239]={-281.67,-900,251.67,-100},
  [240]={-200,-862.5,450,112.5},
  [242]={248.64,-884.72,1186.68,522.34},
  [243]={495.3,-934.72,1500.01,572.34},
  [247]={-9908.33,522.92,-8233.33,3035.42},
  [248]={-223.83,-371.73,98.25,111.38},
  [250]={-286.83,-876.25,304.4,10.59},
  [251]={-286.83,-876.25,304.4,10.59},
  [252]={-286.83,-876.25,304.4,10.59},
  [253]={-286.83,-876.25,304.4,10.59},
  [254]={-286.83,-876.25,304.4,10.59},
  [255]={-286.83,-876.25,304.4,10.59},
  [279]={-410.15,-375.95,214.17,560.53},
  [280]={550,-827.5,1200,147.5},
  [281]={-208.33,-1158.75,883.33,478.75},
  [287]={-7727.07,-1344.05,-7394.12,-844.62},
  [288]={-7777.07,-1379.05,-7344.12,-729.62},
  [289]={-7757.07,-1369.05,-7324.12,-719.62},
  [290]={-7637.07,-1419.05,-7204.12,-769.62},
  [291]={-337.51,-796.62,35.33,-237.36},
  [292]={-267.51,-1016.62,65.33,-517.36},
  [300]={2209.85,570.89,2682.55,1279.94},
  [301]={1858.68,1322.47,2349.64,2058.92},
  [302]={1616.86,947.99,2030.18,1567.97},
  [303]={93.91,-482.46,307.37,-162.27},
  [304]={1600.64,-562.42,2009.1,50.27},
  [305]={812.42,1040.69,1281.29,1743.99},
  [306]={104.33,-68.64,317.7,251.41},
  [307]={44.33,-128.64,337.7,311.41},
  [308]={34.32,-113.64,307.71,296.44},
  [309]={-66.32,-174.12,287.71,356.92},
  [310]={-319.88,2003.77,-84.93,2356.2},
  [311]={-303.21,2147.56,-161.6,2359.98},
  [312]={-193.22,2103.77,-91.6,2256.2},
  [313]={-193.21,2103.77,-91.59,2256.2},
  [314]={-193.21,2103.77,-91.59,2256.2},
  [315]={-182.55,2080.77,-50.26,2279.2},
  [316]={-278.22,2023.77,-96.6,2296.2},
  [317]={3338.97,-3617.68,3809.45,-2911.96},
  [318]={3498.97,-3967.68,4169.45,-2961.96},
  [319]={-9510.98,138.08,-7659.29,2915.62},
  [320]={-8703.5,1538.07,-8051.8,2515.63},
  [321]={-8720.17,1738.07,-8335.13,2315.63},
  [1002295]={-286.83,-876.25,304.4,10.59},
  [1002296]={-286.83,-876.25,304.4,10.59},
  [1002297]={-286.83,-876.25,304.4,10.59},
  [1029591]={f={0.000427643649,-0.000935866723,0.705706002,-0.00139861059,-0.000681062073,1.10301953}, -240.11,-229.69,770.37,911.6},
  [1029592]={f={-0.00155975827,-0.000635708301,1.14295272,-0.00131670934,0.00209506188,0.135627296}, -60.9,-5.68,604.35,695.07},
  [1029701]={f={-3.44032576e-05,-0.000591689328,1.70637256,-0.000778133752,-6.22158621e-05,-9.65997596}, -13995.06,1924.59,-12568.17,3697.63},
  [1029702]={f={0.00185345066,-0.00145505076,29.4635405,-0.00219185131,-0.00271341026,-21.9499762}, -13790.97,2415.45,-13283.76,2907.67},
  [1029741]={f={-5.70003483e-05,-0.00113399428,4.66522481,-0.00141047753,0.000124338584,4.96943954}, 3085.5,3041.56,3868.75,3954.99},
  [1029742]={f={-2.48700801e-05,-0.00217925774,8.17307384,-0.00320352038,1.20675355e-05,12.1648015}, 3497.42,3248.05,3811.29,3710.46},
  [1029743]={f={-0.00119483873,-1.38618623e-05,4.49611396,5.08652038e-05,0.00175491323,-4.96786355}, 2887.53,2722.68,3731.36,3316.97},
  [1029744]={f={-0.00135098015,-4.58112629e-05,5.53940761,-4.63281087e-05,0.00217396815,-5.7510506}, 3252.43,2715.06,4007.69,3190.48},
  [1029745]={f={-0.00157280251,-0.000150303178,6.47310645,-0.000131901776,0.00241486827,-6.30895797}, 3174.04,2788.07,3845.91,3234.56},
  [1029746]={f={0.000486125392,0.0020319731,-7.18438502,0.00324089969,-0.000711023836,-8.58567472}, 3254.06,2687.04,3649.82,3224.76},
  [1029941]={f={-0.0032572599,-0.000118239879,-27.9573127,-4.8026539e-05,0.00464631506,-13.5055459}, -9000.03,2813.77,-8685.33,3032.09},
  [1029942]={f={-0.0032572599,-0.000118239879,-27.9573127,-4.8026539e-05,0.00464631506,-13.5055459}, -9000.03,2813.77,-8685.33,3032.09},
  [1029981]={f={1.23094912e-06,-0.000972890659,-1.50980253,-0.00149192955,2.64899601e-06,-5.30370627}, -4229.79,-2585.09,-3557.69,-1556.37},
  [1029991]={f={-4.28467029e-07,-0.000981261205,0.763790507,-0.00152099438,4.97891648e-06,2.96022814}, 1287.99,-241.57,1948.79,777.81},
  [1030011]={f={2.64059354e-05,-0.000776482686,-0.349678761,-0.00114599326,4.68149464e-05,-6.03173268}, -6215.57,-1949.57,-5289.07,-630.2},
  [1029811]={f={0,-0.000419768441,2.32470211,-0.000629652662,0,-2.77828336}, -5952.94,3637.39,-4412.41,5538.06},
  [1029812]={f={0,-0.000689901559,3.30494941,-0.00103485234,0,-4.77201805}, -5548.64,3577.09,-4611.30,4790.47},
  [1029813]={f={0,-0.00230408219,11.9156749,-0.00345612329,0,-16.8934137}, -5168.63,4849.37,-4887.97,5171.55},
  [1029814]={f={0,-0.00242360231,34.8964051,-0.00363540346,0,-17.0149908}, -4947.18,14144.05,-4680.36,14398.57},
  [1030391]={f={-1.66400088e-05,-0.000569247816,-2.03759388,-0.00082965958,3.41339902e-06,-5.48547463}, -7838.04,-5142.26,-6625.65,-3350.54},
  [1030521]={f={0,-0.000551084492,0.409993583,-0.000826626738,0,1.14527087}, 212.03,-226.57,1385.48,743.98},
  [1030522]={f={0,-0.000565922652,0.0762661756,-0.000848883978,0,1.32097208}, 413.45,-650.17,1556.13,134.76},
  [1030651]={f={1.64361006e-05,-0.00109565539,0.509038392,-0.00162749129,1.02562766e-05,0.760488028}, -150,-450.35,470.25,471.65},
}
-- [비행 지점 번호] = { 대륙, 진영(1 얼라 2 호드 3 둘 다), x, y, z }
D.taxi = {
  [2]={0,1,-8832.77,478.62,109.62},
  [4]={0,1,-10628.89,1036.68,34.06},
  [5]={0,1,-9429.1,-2231.4,68.65},
  [6]={0,1,-4821.78,-1155.44,502.21},
  [7]={0,1,-3792.26,-783.29,9.06},
  [8]={0,1,-5421.91,-2930.01,347.25},
  [10]={0,2,478.86,1536.59,131.32},
  [11]={0,2,1568.62,267.97,-43.1},
  [12]={0,1,-10515.46,-1261.65,41.34},
  [13]={0,2,-0.06,-859.91,58.83},
  [14]={0,1,-711.48,-515.48,26.11},
  [16]={0,1,-1240.53,-2515.11,22.16},
  [17]={0,2,-916.29,-3496.89,70.45},
  [18]={0,2,-14444.29,509.62,26.2},
  [19]={0,1,-14473.05,464.15,36.43},
  [20]={0,2,-12414.18,146.29,3.28},
  [21]={0,2,-6633.99,-2180.05,244.14},
  [22]={1,2,-1197.21,29.71,176.95},
  [23]={1,2,1677.59,-4315.71,61.17},
  [25]={1,2,-441.8,-2596.08,96.06},
  [26]={1,1,6341.38,557.68,16.29},
  [27]={1,1,8643.59,841.05,23.3},
  [28]={1,1,2827.34,-289.24,107.16},
  [29]={1,2,966.57,1040.32,104.27},
  [30]={1,2,-5407.71,-2414.3,90.32},
  [31]={1,1,-4491.88,-775.89,-39.52},
  [32]={1,1,-3825.37,-4516.58,10.44},
  [33]={1,1,2681.13,1461.68,232.88},
  [37]={1,1,139.24,1325.82,193.5},
  [38]={1,2,-1767.64,3263.89,4.94},
  [39]={1,1,-7223.97,-3734.59,8.39},
  [40]={1,2,-7048.89,-3780.36,10.19},
  [41]={1,1,-4373.8,3338.65,12.27},
  [42]={1,2,-4419.86,199.31,25.06},
  [43]={0,1,283.74,-2002.76,194.74},
  [44]={1,2,3661.52,-4390.38,113.05},
  [45]={0,1,-11112.25,-3435.74,79.09},
  [48]={1,2,5068.4,-337.22,367.41},
  [49]={1,1,7458.45,-2487.21,462.33},
  [52]={1,1,6799.24,-4742.44,701.5},
  [53]={1,2,6813.06,-4611.12,710.67},
  [55]={1,2,-3147.39,-2842.18,34.61},
  [56]={0,2,-10456.97,-3279.25,21.35},
  [58]={1,2,3374.71,996.97,5.19},
  [61]={1,2,2302.39,-2524.55,104.4},
  [62]={1,1,7793.61,-2403.47,489.32},
  [63]={1,2,7787.72,-2404.1,489.56},
  [64]={1,1,2721.99,-3880.64,100.87},
  [65]={1,1,6205.88,-1949.63,571.29},
  [66]={0,1,931.32,-1430.11,64.67},
  [67]={0,1,2271.09,-5340.8,87.11},
  [68]={0,2,2327.41,-5286.89,81.78},
  [69]={1,2,7470.39,-2123.38,492.34},
  [70]={0,2,-7504.03,-2187.54,165.53},
  [71]={0,1,-8364.61,-2738.35,185.46},
  [72]={1,2,-6811.39,836.74,49.81},
  [73]={1,1,-6761.83,772.03,88.91},
  [74]={0,1,-6552.59,-1168.27,309.31},
  [75]={0,2,-6554.93,-1100.05,309.57},
  [76]={0,2,-635.26,-4720.5,5.38},
  [77]={1,2,-2380.67,-1882.67,95.85},
  [79]={1,3,-6113.82,-1142.7,-187.63},
  [80]={1,3,-894.59,-3773.01,11.48},
  [84]={0,3,2998.71,-3050.1,117.19},
  [85]={0,3,3109.31,-4285.13,109.45},
  [86]={0,3,2499.23,-4742.85,93.5},
  [87]={0,3,1857.56,-3658.47,143.73},
  [559]={1,3,5283.19,-3306.7,1658.93},
  [3203]={0,2,-7923.74,-4782.96,21.58},
  [3242]={1,3,4393.52,-2836.35,1108.13},
  [3276]={0,1,-9104.1,-4830.47,23.19},
}

----------------------------------------------------------------------
-- 내 위치 찾기 (Forever Dungeon Routes 1.4.0 Locator.lua 를 옮김 · MIT)
-- 던전 안에선 게임이 좌표를 안 알려줘요. 대신 "추적 중인 지도 핀까지 거리"는 알려줘서
-- 비행 조련사 몇 곳을 잠깐씩 추적 → 거리 → 삼변 측량으로 내 자리를 구해요.
-- 지도 볼 때만 · 전투 중 · 죽었을 땐 안 해요. 내가 추적하던 퀘스트 · 핀은 매번 되돌려 놔요.
----------------------------------------------------------------------
local L = {}
ns.DungeonLocator = L

local TAXI = (Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode) or 2
local TYPE = Enum and Enum.SuperTrackingType
    or { Quest = 0, UserWaypoint = 1, Corpse = 2, Scenario = 3, Content = 4, PartyMember = 5, MapPin = 6, Vignette = 7 }
local ANCHORS, MIN_READINGS = 6, 4
local PAUSE, FRESH, WAIT_FRAMES = 2, 5, 5     -- 2초마다 한 번 (추적을 바꾸면 게임 화면이 같이 바빠져서 너무 자주는 버벅여요)
local MAX_RESIDUAL, GIVE_UP, BACK_OFF = 4, 6, 5

local fix, holding, holdUntil = nil, false, 0
local round, blocked, silent, waitUntil = nil, nil, 0, 0
local anchorsFor, refused, last = {}, {}, nil
L.want = nil       -- Dungeon.lua 가 채워요: function() return 지금던전키, 층목록 end (지도에 던전이 떠 있을 때만)

local function Safe(v) if issecretvalue and issecretvalue(v) then return nil end return v end
local function now() return GetTime and GetTime() or time() end
local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local r = { pcall(fn, ...) }
    if not r[1] then return nil end
    return unpack(r, 2)
end
local function supported()
    return C_SuperTrack and C_Navigation and type(C_SuperTrack.SetSuperTrackedMapPin) == "function"
        and type(C_SuperTrack.GetSuperTrackedMapPin) == "function" and type(C_Navigation.GetDistance) == "function"
end

local function noteTracking()
    local st = C_SuperTrack
    local s = {}
    s.kind = call(st.GetHighestPrioritySuperTrackingType)
    s.pinType, s.pinID = call(st.GetSuperTrackedMapPin)
    s.quest = call(st.GetSuperTrackedQuestID)
    s.waypoint = call(st.IsSuperTrackingUserWaypoint)
    s.contentType, s.contentID = call(st.GetSuperTrackedContent)
    s.vignette = call(st.GetSuperTrackedVignette)
    for _, v in pairs(s) do if issecretvalue and issecretvalue(v) then return nil end end
    return s
end
local function restoreTracking(s)
    local st = C_SuperTrack
    if not s then return end
    local k = s.kind
    if k == TYPE.MapPin and s.pinType and s.pinID then call(st.SetSuperTrackedMapPin, s.pinType, s.pinID)
    elseif (k == TYPE.UserWaypoint or (k == nil and s.waypoint)) and s.waypoint then call(st.SetSuperTrackedUserWaypoint, true)
    elseif k == TYPE.Content and s.contentType and s.contentID then call(st.SetSuperTrackedContent, s.contentType, s.contentID)
    elseif k == TYPE.Vignette and s.vignette then call(st.SetSuperTrackedVignette, s.vignette)
    elseif type(s.quest) == "number" and s.quest > 0 then call(st.SetSuperTrackedQuestID, s.quest)
    else call(st.ClearSuperTrackedMapPin) end
end

-- 층들의 가운데 (세계 좌표)
local function Middle(floors)
    local sx, sy, n = 0, 0, 0
    for _, fl in ipairs(floors) do
        local w = D.world[fl]
        if w and w.f then
            local f = w.f
            local det = f[1] * f[5] - f[2] * f[4]
            if det ~= 0 then
                local du, dv = 0.5 - f[3], 0.5 - f[6]
                sx, sy, n = sx + (du * f[5] - f[2] * dv) / det, sy + (f[1] * dv - du * f[4]) / det, n + 1
            end
        elseif w then
            sx, sy, n = sx + (w[1] + w[3]) / 2, sy + (w[2] + w[4]) / 2, n + 1
        end
    end
    if n == 0 then return end
    return sx / n, sy / n
end

-- 둘레 여섯 방향에서 가장 가까운 내 진영 비행 조련사 (+ 거절당할 때를 위한 여분 3)
local function PickAnchors(key, floors)
    local fac = Safe(UnitFactionGroup and UnitFactionGroup("player"))
    local side = fac == "Alliance" and 1 or fac == "Horde" and 2 or 3
    local ck = tostring(key) .. ":" .. side
    if anchorsFor[ck] then return anchorsFor[ck] end
    local mx, my = Middle(floors)
    if not mx then return end
    local atan2 = math.atan2 or math.atan
    local sectors, rest = {}, {}
    for id, nd in pairs(D.taxi) do
        if nd[2] == 3 or side == 3 or nd[2] == side then
            local dx, dy = nd[3] - mx, nd[4] - my
            local dist = math.sqrt(dx * dx + dy * dy)
            local s = math.floor(((atan2(dy, dx) + math.pi) / (2 * math.pi)) * ANCHORS) % ANCHORS + 1
            local e = { id = id, dist = dist }
            if not sectors[s] or dist < sectors[s].dist then
                if sectors[s] then rest[#rest + 1] = sectors[s] end
                sectors[s] = e
            else rest[#rest + 1] = e end
        end
    end
    local list = {}
    for s = 1, ANCHORS do if sectors[s] then list[#list + 1] = sectors[s].id end end
    table.sort(rest, function(a, b) return a.dist < b.dist end)
    for _, e in ipairs(rest) do if #list >= ANCHORS + 3 then break end list[#list + 1] = e.id end
    anchorsFor[ck] = list
    return list, mx, my
end

local function solve3(A, b)
    local m = { { A[1][1], A[1][2], A[1][3], b[1] }, { A[2][1], A[2][2], A[2][3], b[2] }, { A[3][1], A[3][2], A[3][3], b[3] } }
    for col = 1, 3 do
        local p = col
        for r = col + 1, 3 do if math.abs(m[r][col]) > math.abs(m[p][col]) then p = r end end
        if math.abs(m[p][col]) < 1e-12 then return nil end
        m[col], m[p] = m[p], m[col]
        for r = col + 1, 3 do
            local f = m[r][col] / m[col][col]
            for c = col, 4 do m[r][c] = m[r][c] - f * m[col][c] end
        end
    end
    local out = {}
    for r = 3, 1, -1 do
        local s = m[r][4]
        for c = r + 1, 3 do s = s - m[r][c] * out[c] end
        out[r] = s / m[r][r]
    end
    return out
end
local function newton(rd, x, y, z)
    for _ = 1, 25 do
        local JtJ = { { 1e-6, 0, 0 }, { 0, 1e-6, 0 }, { 0, 0, 1e-6 } }
        local Jtr = { 0, 0, 0 }
        for _, r in ipairs(rd) do
            local dx, dy, dz = x - r.x, y - r.y, z - r.z
            local range = math.sqrt(dx * dx + dy * dy + dz * dz)
            if range < 1e-6 then return nil end
            local j = { dx / range, dy / range, dz / range }
            local mis = range - r.d
            for a = 1, 3 do
                Jtr[a] = Jtr[a] + j[a] * mis
                for b = 1, 3 do JtJ[a][b] = JtJ[a][b] + j[a] * j[b] end
            end
        end
        local st = solve3(JtJ, Jtr)
        if not st then return nil end
        x, y, z = x - st[1], y - st[2], z - st[3]
        if x ~= x or y ~= y or z ~= z then return nil end
        if math.abs(st[1]) + math.abs(st[2]) + math.abs(st[3]) < 1e-4 then break end
    end
    local sum = 0
    for _, r in ipairs(rd) do
        local range = math.sqrt((x - r.x) ^ 2 + (y - r.y) ^ 2 + (z - r.z) ^ 2)
        sum = sum + (range - r.d) ^ 2
    end
    return x, y, z, math.sqrt(sum / #rd)
end
local function linearStart(rd, mz)
    local a1 = rd[1]
    local q1 = a1.x * a1.x + a1.y * a1.y + (a1.z - mz) ^ 2
    local s11, s12, s22, v1, v2 = 0, 0, 0, 0, 0
    for i = 2, #rd do
        local r = rd[i]
        local ax, ay = r.x - a1.x, r.y - a1.y
        local rhs = (a1.d * a1.d - r.d * r.d + r.x * r.x + r.y * r.y + (r.z - mz) ^ 2 - q1) / 2
        s11, s12, s22 = s11 + ax * ax, s12 + ax * ay, s22 + ay * ay
        v1, v2 = v1 + ax * rhs, v2 + ay * rhs
    end
    local det = s11 * s22 - s12 * s12
    if math.abs(det) < 1e-9 then return nil end
    return (v1 * s22 - s12 * v2) / det, (s11 * v2 - v1 * s12) / det
end
local HEIGHTS = { -900, -300, 300, 900 }
function L.Solve(rd, sx0, sy0)
    if #rd < MIN_READINGS then return nil end
    local mz = 0
    for _, r in ipairs(rd) do mz = mz + r.z end
    mz = mz / #rd
    local sx, sy = linearStart(rd, mz)
    if not sx or sx ~= sx or sy ~= sy then sx, sy = sx0 or 0, sy0 or 0 end
    local best
    for _, dz in ipairs(HEIGHTS) do
        local x, y, z, mis = newton(rd, sx, sy, mz + dz)
        if x and (not best or mis < best[4]) then best = { x, y, z, mis } end
    end
    if not best then return nil end
    return best[1], best[2], best[3], best[4]
end

local function inCombat()
    return Safe(InCombatLockdown and InCombatLockdown()) == true
        or Safe(UnitAffectingCombat and UnitAffectingCombat("player")) == true
end
local whyNot = "아직"
local noNavKey = {}   -- [던전 키] = 거리를 못 받은 던전 (이번 접속만)
local function Wanted()
    if LeelMapDB then LeelMapDB.dposNoNav = nil end   -- 예전 판에서 남은 표시 지우기
    if blocked or not supported() or type(L.want) ~= "function" then whyNot = "꺼짐/지원 안 됨"; return end
    if LeelMapDB and LeelMapDB.dpos == false then whyNot = "꺼 둠"; return end
    local key, floors = L.want()
    if not key then whyNot = "지도에 지금 던전이 안 떠 있음"; return end
    if noNavKey[key] then whyNot = "이 던전은 게임이 거리를 안 알려줘요 (이번 접속 동안 쉬어요)"; return end
    if Safe(IsInInstance()) ~= true then whyNot = "던전 밖"; return end
    local x, y = UnitPosition("player")
    if type(Safe(x)) == "number" and type(Safe(y)) == "number" then whyNot = "게임 좌표가 있음"; return end
    if inCombat() or Safe(UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) == true then whyNot = "전투 중"; return end
    whyNot = "재는 중"
    return key, floors
end
local diag = { secret = 0, nilD = 0, notTracked = 0, tried = 0 }
local function distanceNow()
    local raw = call(C_Navigation.GetDistance)
    if issecretvalue and issecretvalue(raw) then diag.secret = diag.secret + 1 elseif raw == nil then diag.nilD = diag.nilD + 1 end
    local d = Safe(raw)
    if type(d) == "number" and d > 0 and d < 1e6 then return d end
end
local function trackedIs(id)
    local k, t = call(C_SuperTrack.GetSuperTrackedMapPin)
    return Safe(k) == TAXI and Safe(t) == id
end
local function track(id)
    round.frames = 0
    diag.tried = diag.tried + 1
    call(C_SuperTrack.SetSuperTrackedMapPin, TAXI, id)
end
local function nextAnchor()
    round.i = round.i + 1
    while round.anchors[round.i] and refused[round.anchors[round.i]] do round.i = round.i + 1 end
    local id = round.anchors[round.i]
    if id and #round.readings < ANCHORS then track(id); return true end
    return false
end
local function finish(why)
    local r = round
    round = nil
    restoreTracking(r.saved)
    waitUntil = now() + PAUSE
    local n = #r.readings
    if n == 0 then
        silent = silent + 1
        -- 길 안내는 받아 주는데 거리가 계속 비어 오면 = 이 게임은 던전 안 거리를 안 알려줘요 → 두 번 만에 멈추고
        --   게임 판(빌드)이 같으면 다음 접속에도 다시 안 해요 (그동안 내 퀘스트 길 안내를 자꾸 바꾸지 않게)
        if silent >= 3 and diag.nilD > 0 and diag.secret == 0 then
            -- 이 던전에서만 이번 접속 동안 멈춰요 (다른 던전에선 될 수 있어요)
            noNavKey[r.key or "?"] = true
            silent = 0
        elseif silent >= GIVE_UP then blocked = "응답 없음" end
    else silent = 0 end
    local x, y, z, res = L.Solve(r.readings, r.mx, r.my)
    local good = x and res <= MAX_RESIDUAL
    if good then
        fix = { x = x, y = y, z = z, key = r.key, t = now(), res = res, n = n }
        holding = false
    end
    last = { n = n, res = res, why = why or (good and "ok") or (x and "오차 큼") or "거리 부족" }
end
local function abort(why) if round then finish(why) end end
local function step()
    local r = round
    r.frames = r.frames + 1
    local id = r.anchors[r.i]
    local d = distanceNow()
    if trackedIs(id) and d and d ~= r.previous then
        local nd = D.taxi[id]
        r.readings[#r.readings + 1] = { x = nd[3], y = nd[4], z = nd[5], d = d, id = id }
        r.previous = d
        if not nextAnchor() then finish() end
        return
    end
    if r.frames >= WAIT_FRAMES then
        if not trackedIs(id) then refused[id] = true; diag.notTracked = diag.notTracked + 1 end
        if not nextAnchor() then finish() end
    end
end
local function start(key, floors)
    local anchors = PickAnchors(key, floors)
    if not anchors or #anchors < MIN_READINGS then whyNot = "가까운 조련사 부족 (" .. (anchors and #anchors or 0) .. ")"; waitUntil = now() + BACK_OFF; return end
    local saved = noteTracking()
    if not saved then whyNot = "길 안내 상태를 못 읽음 (숨김)"; waitUntil = now() + BACK_OFF; return end
    local mx, my = Middle(floors)
    round = { anchors = anchors, i = 0, readings = {}, saved = saved, key = key, mx = mx, my = my, previous = distanceNow() }
    if not nextAnchor() then round = nil end
end

local fr = CreateFrame("Frame")
fr:RegisterEvent("PLAYER_REGEN_DISABLED")
fr:RegisterEvent("PLAYER_REGEN_ENABLED")
fr:RegisterEvent("PLAYER_LEAVING_WORLD")
pcall(fr.RegisterEvent, fr, "SUPER_TRACKING_CHANGED")
fr:SetScript("OnEvent", function(_, ev)
    if ev == "SUPER_TRACKING_CHANGED" then
        if round then
            local k, t = call(C_SuperTrack.GetSuperTrackedMapPin)
            k, t = Safe(k), Safe(t)
            local ours = false
            if k == TAXI then for _, id in ipairs(round.anchors) do if id == t then ours = true break end end end
            if not ours then round = nil; waitUntil = now() + BACK_OFF end
        end
        return
    end
    if ev == "PLAYER_REGEN_ENABLED" then holdUntil = now() + FRESH; return end
    abort(ev == "PLAYER_REGEN_DISABLED" and "전투" or "나감")
    if ev == "PLAYER_REGEN_DISABLED" then holding, holdUntil = fix ~= nil, math.huge
    else fix, holding = nil, false end
end)
fr:SetScript("OnUpdate", function()
    if round then
        if not Wanted() then abort("멈춤"); return end
        step()
    elseif now() >= waitUntil then
        local key, floors = Wanted()
        if key then start(key, floors) else waitUntil = now() + 0.25 end
    end
end)

L.Note, L.Restore = noteTracking, restoreTracking   -- 위치 시험 (DungeonOver.lua) 이 길 안내를 되돌릴 때 써요
function L.Held() return holding and fix ~= nil and (inCombat() or now() <= holdUntil) end
-- 찾은 자리 (세계 x, y) · 그 던전 키 · 전투 중 흐리게?
function L.Get(key)
    if not fix or blocked or (LeelMapDB and LeelMapDB.dpos == false) then return end
    if fix.key ~= key then return end
    if now() - fix.t > FRESH and not L.Held() then return end
    return fix.x, fix.y, L.Held()
end
-- 세계 좌표 → 층 지도 (0~1)
function L.ToFloor(floor, x, y)
    local w = D.world[floor]
    if not w then return end
    if w.f then local f = w.f; return f[1] * x + f[2] * y + f[3], f[4] * x + f[5] * y + f[6] end
    return (w[4] - y) / (w[4] - w[2]), (w[3] - x) / (w[3] - w[1])
end
function L.Describe()
    if not supported() then return "이 게임 버전에선 안 돼요" end
    if blocked then return "멈춤 (" .. blocked .. ")" end
    local t = round and "재는 중" or "켜짐"
    if fix then t = t .. (" · %.1f초 전 · 오차 %.1f야드 · 거리 %d개"):format(now() - fix.t, fix.res, fix.n) end
    if last then t = t .. (" · 마지막: %s (%d개)"):format(tostring(last.why), last.n) end
    -- 원인 찾기용: 조련사 몇 곳 시도 · 게임이 길 안내를 거절 · 거리값이 숨겨짐 · 거리값 없음
    t = t .. (" · 시도 %d · 거절 %d · 숨김 %d · 없음 %d"):format(diag.tried, diag.notTracked, diag.secret, diag.nilD)
    local x = UnitPosition and UnitPosition("player")
    t = t .. " · 좌표 " .. ((issecretvalue and issecretvalue(x)) and "숨김" or (x == nil and "없음" or "있음")) .. " · 상태: " .. whyNot
    return t
end
function L.Reset()
    if round then finish("reset") end
    fix, blocked, silent, waitUntil, last = nil, nil, 0, 0, nil
    holding, holdUntil, anchorsFor, refused = false, 0, {}, {}
    diag.secret, diag.nilD, diag.notTracked, diag.tried = 0, 0, 0, 0
    wipe(noNavKey)   -- /르엘던전위치 켜기 = 다시 시도
end

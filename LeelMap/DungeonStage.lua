-- Leel Map / DungeonStage.lua
-- 던전 고르는 방: 가운데 탁자 위에 던전 모형이 떠 있어요 (방 그림은 블렌더로 만들었어요 · tools/stage)
--   왼쪽 = 길 · 층 (톱니를 누르면 설정) · 오른쪽 = 우두머리 (누르면 건너뛰기) · 아래 = 던전 모형 줄
local ADDON, map = ...
-- (자동으로 만든 파일: leeldungeonmap/tools/src/Panel.lua 에서 · 여기서 고치지 않아요)
local G = _G.LeelUI
local ns = setmetatable({ Map = map, MEDIA = "Interface\\AddOns\\LeelMap\\media\\" }, { __index = function(_, k)
    if k == "FONT" then return (G and G.FONT) or STANDARD_TEXT_FONT end
    if k == "db" then LeelMapDB = LeelMapDB or {}; return { map = LeelMapDB } end
end })
function ns.LANG() if (GetLocale and GetLocale() == "koKR") or (G and G.lang == "ko") then return "ko" end return "en" end
function ns.L(s) if G and G.L then return G.L(s) end return s end
local L, M = ns.L, ns.Map
local D = _G.LeelMapDungeonData
local MEDIA = ns.MEDIA
local NUM = MEDIA .. "BarlowCondensed-ExtraBoldItalic.ttf"
local MINT, GOLD, TX, DIM, PINK = { 0.55, 1, 0.83 }, { 1, 0.84, 0.43 }, { 0.97, 0.93, 0.91 }, { 0.84, 0.77, 0.77 }, { 0.98, 0.7, 0.78 }
local W, H, NB = 1280, 800, 13          -- 자리는 모두 1280 x 800 기준 · 창 전체를 줄여서 맞춰요
local f, cur, floor, boff, mode = nil, nil, nil, 0, "way"
local list
local function DB() return ns.db.map end
local function KO() return ns.LANG() == "ko" end
local function In() return IsInInstance and IsInInstance() end
-- 던전 · 공격대 나누기: 왼쪽 위 글자 단추 (sec) · 3D 지도가 아직 없는 공격대는 이름만 흐리게 (soon)
local sec = "party"
local RAIDS = { { key = "barrowdeeps", ko = "지하 심굴", en = "Barrow Deeps" }, { key = "hyjalsummit" }, { key = "onyxia" } }
local function Has(d) return M.RouteOf(d.key) and M.ModelArt(d.floors[1]) and true or false end
local function List(k)
    if not list then
        list = { party = {}, raid = {} }
        local at = {}
        for _, d in ipairs(D.dungeons) do at[d.key] = d; if not d.raid and Has(d) then list.party[#list.party + 1] = d end end
        for _, q in ipairs(RAIDS) do
            local d = at[q.key]
            if d and Has(d) then list.raid[#list.raid + 1] = d
            elseif d or q.ko then list.raid[#list.raid + 1] = { key = q.key, ko = d and d.ko or q.ko, en = d and d.en or q.en, soon = true } end
        end
    end
    return list[k or sec]
end
local function First(k) for i, d in ipairs(List(k)) do if not d.soon then return i, d end end end
-- 보던 던전이 어느 쪽인지도 여기서 정해요
local function Index(key)
    for _, k in ipairs({ "party", "raid" }) do for i, d in ipairs(List(k)) do if d.key == key and not d.soon then sec = k; return i, d end end end
    sec = "party"
    for _, d in ipairs(D.dungeons) do if d.key == key and d.raid and First("raid") then sec = "raid" end end
    return First(sec)
end
local function Name(d) return KO() and d.ko or d.en end
local function FS(p, z, c, j) local t = p:CreateFontString(nil, "OVERLAY"); t:SetFont(ns.FONT, z, "OUTLINE"); t:SetShadowColor(0, 0, 0, 0.9); t:SetShadowOffset(1, -2); t:SetTextColor(c[1], c[2], c[3]); t:SetJustifyH(j or "LEFT"); return t end
local function Tex(p, file, layer, sub, c, a, add) local t = p:CreateTexture(nil, layer, nil, sub or 0); t:SetTexture(MEDIA .. file); if c then t:SetVertexColor(c[1], c[2], c[3], a or 1) elseif a then t:SetAlpha(a) end; if add then t:SetBlendMode("ADD") end; return t end
local function At(o, p, x, y, pt) o:ClearAllPoints(); o:SetPoint(pt or "CENTER", p, "TOPLEFT", x, -y) end
local function Btn(p, w, h) local b = CreateFrame("Button", nil, p); b:SetSize(w, h); return b end
local function Go() if M.DungeonWayTouch then pcall(M.DungeonWayTouch) end; if _G.LeelMap_DungeonOverRefresh then pcall(_G.LeelMap_DungeonOverRefresh) end end
local function Preview() return M.DungeonPreview and M.DungeonPreview() or nil end
local Paint, PaintModel
-- 미리 가보기: 표시가 고른 길을 저절로 걸어요 (pv = 지금 보는 중)
local pv
local BIG, SPD = 2.3, { 1, 2, 4 }
local PaintWalk, WalkMove
local function WalkStop() if not pv then return end; pv = nil; if f then f.born = 0.35 end; Paint() end
local function WalkStart()
    local pts, todo, total = nil, nil, nil
    if M.WalkPlan then pts, todo, total = M.WalkPlan(cur) end
    if not pts then pv = nil; return end
    pv = { pts = pts, todo = todo, total = math.max(1, total), at = 0, i = 1, no = 1, play = true, hold = 0.8, big = pv and pv.big, spd = pv and pv.spd or 1 }
    floor = pts[1][1]; f.born = 0.35; Paint()
end
local function WalkSpot()
    local p = pv.pts
    local i = pv.i
    if p[i][4] > pv.at then i = 1 end
    while i < #p - 1 and p[i + 1][4] < pv.at do i = i + 1 end
    pv.i = i
    local a, b = p[i], p[i + 1]
    if a[1] ~= b[1] or b[4] <= a[4] then return b[1], b[2], b[3] end
    local k = math.max(0, math.min(1, (pv.at - a[4]) / (b[4] - a[4])))
    return a[1], a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k
end
local function WalkTo(at, no)          -- 그 자리로 (막대 · 할 일 · 화살표)
    pv.at = math.max(0, math.min(pv.total, at)); pv.hold = no and 1 or 0
    pv.no = no or #pv.todo
    if not no then for i, q in ipairs(pv.todo) do if q[1] >= pv.at - 0.5 then pv.no = i break end end end
    local fl = WalkSpot()
    if fl ~= floor then floor = fl; f.born = 0.35; Paint() else WalkMove(true) end
end
local function WalkStep(n) local i = math.max(1, math.min(#pv.todo, pv.no + n)); WalkTo(i > 1 and pv.todo[i - 1][1] + 0.6 or 0, i) end
-- 모형마다 번진 그림자 (ldm_rim 한 장에 16 x 8 칸 · tools/stage/bake.py)
local SIL, sn = {}, 0
for w in ("213_big 2353_big 238_stack 242_stack 243_stack 306_stack 307_stack 308_stack 309_stack 317_big 318_big a1_stack a2_stack b1_stack b2_stack b3_stack b4_stack b5_stack b6_stack bar1_stack bar2_stack bfd1_stack bfd2_stack bfd3_stack dal1_stack dal2_stack dmn1_stack dmn2_stack drc1_stack drc2_stack e1_stack e2_stack exc1_big gno1_stack gno2_stack gno3_stack gno4_stack hot1_big hy1_stack hy2_stack hy3_stack hy4_stack kr1_big l250_stack l251_stack l252_stack l253_stack l254_stack l255_stack m1_stack m2_stack ony_stack rfd1_big rfk1_big rul1_big s1_big sfk1_stack sfk2_stack sfk3_stack sfk4_stack sfk5_stack sfk6_stack sfk7_stack sma1_big smc1_big smg1_big sml1_big stk1_big t1_stack t2_stack t3_stack u1_stack u2_stack u3_stack ul1_stack ul2_stack w1_stack w2_stack wac1_big z1_big"):gmatch("%S+") do SIL["dmb_" .. w] = sn; sn = sn + 1 end
local function Sil(t, name) local i = SIL[name]; if not i then t:SetTexture(nil) return end; local x, y = i % 16, math.floor(i / 16); t:SetTexture(MEDIA .. "ldm_rim"); t:SetTexCoord(x / 16, (x + 1) / 16, y / 8, (y + 1) / 8) end

local function Choose(key, fl)
    if key == cur and not fl then return end
    pv = nil
    cur, floor, boff = key, fl, 0
    DB().panelLast = key; Index(key)
    local m = DB().panelSec or {}; DB().panelSec = m; m[sec] = key
    if f then f.born = 0 end
    Paint()
end
local function Step(n)
    local i = Index(cur); local l = List()
    for _ = 1, #l do i = (i - 1 + n) % #l + 1; if not l[i].soon then return Choose(l[i].key) end end
end
local function Section(k)          -- 던전 · 공격대 단추: 그쪽에서 마지막에 본 곳으로
    if k == sec and not pv then return end
    local m = DB().panelSec or {}; DB().panelSec = m; if cur then m[sec] = cur end          -- 보던 곳을 적어 두고 넘어가요
    local to = m[k]
    local _, d = First(k); if not d then return end
    for _, q in ipairs(List(k)) do if q.key == to and not q.soon then d = q end end
    mode = "way"; Choose(d.key)
end

local OPT = {
    { "dover", "던전에 들어가면 지도 띄우기" }, { "doverEasy", "쉬운 안내" }, { "doverM", "던전에서 M = 큰 지도" }, { "doverMe", "내 자리 보이기" },
}
local SIZE = { { "doverScale", "작은 지도", 100, 60, 200, 10 }, { "doverBigScale", "큰 지도", 100, 50, 150, 10 }, { "doverAlpha", "진하기", 85, 20, 100, 5 } }

-- 왼쪽 한 줄 (마름모 + 글 + 작은 글)
local function Row(i)
    local b = f.left[i]
    if b then return b end
    b = Btn(f, 250, 46); f.left[i] = b
    b.glow = Tex(b, "glow_soft", "BACKGROUND", 1, MINT, 0.8, true); b.glow:SetSize(64, 64); b.glow:SetPoint("CENTER", b, "TOPLEFT", 12, -15)
    b.dia = Tex(b, "ldm_dia", "ARTWORK"); b.dia:SetPoint("CENTER", b, "TOPLEFT", 12, -15)
    b.t = FS(b, 23, TX); b.t:SetPoint("LEFT", b, "TOPLEFT", 36, -15)
    b.hi = FS(b, 14, DIM); b.hi:SetPoint("LEFT", b, "TOPLEFT", 36, -38); b.hi:SetWidth(232); b.hi:SetWordWrap(false)
    b:SetScript("OnEnter", function(s)
        if not s.on then s.t:SetTextColor(1, 1, 1) end
        if s.tip then GameTooltip:SetOwner(s, "ANCHOR_RIGHT"); GameTooltip:SetText(s.t:GetText() or "", 1, 0.84, 0.88); GameTooltip:AddLine(s.tip, 1, 1, 1, true); GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function(s) GameTooltip:Hide(); local c = s.on and MINT or TX; s.t:SetTextColor(c[1], c[2], c[3]) end)
    return b
end
local function SetRow(b, y, text, hint, on, fn, small)
    At(b, f, 46, y, "TOPLEFT"); b.on = on; b.t:SetFont(ns.FONT, small and 19 or on and 26 or 23, "OUTLINE"); b.t:SetText(text); b.hi:SetText(hint or ""); b.tip = hint
    local c = on and MINT or TX; b.t:SetTextColor(c[1], c[2], c[3]); b.glow:SetShown(on)
    local z = on and 17 or 10; b.dia:SetSize(z, z); if on then b.dia:SetVertexColor(MINT[1], MINT[2], MINT[3], 1) else b.dia:SetVertexColor(DIM[1], DIM[2], DIM[3], 0.9) end
    b:SetHeight(hint and 46 or 30); b:SetScript("OnClick", fn); b:Show()
end

local function Build()
    f = CreateFrame("Frame", "LeelMapStagePanel", UIParent); f:SetSize(W, H); f:SetFrameStrata("HIGH"); f:SetPoint("CENTER"); f:EnableMouse(true); f:Hide()
    local k = math.min(0.78, (UIParent:GetWidth() - 20) / (W + 120), (UIParent:GetHeight() - 20) / (H + 120)); f:SetScale(k)
    f:SetMovable(true); f:SetClampedToScreen(false); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    if UISpecialFrames then tinsert(UISpecialFrames, "LeelMapStagePanel") end
    f.bg = Tex(f, "ldm_stage", "BACKGROUND", -8); f.bg:SetPoint("TOPLEFT", -60, 60); f.bg:SetPoint("BOTTOMRIGHT", 60, -60)
    -- 액자의 민트 보석: 은은하게 반짝
    f.gem = {}
    for _, g in ipairs({ { 19, 19, 74 }, { 1261, 19, 74 }, { 19, 781, 74 }, { 1261, 781, 74 }, { 640, -10, 110 }, { 640, 810, 96 }, { -8, 400, 46 }, { 1288, 400, 46 } }) do
        local t = Tex(f, "glow_soft", "BACKGROUND", -6, { 0.3, 1, 0.72 }, 0.5, true); t:SetSize(g[3], g[3]); At(t, f, g[1], g[2]); f.gem[#f.gem + 1] = t
    end
    -- 횃불 둘레 일렁임
    f.fire = {}
    for i, x in ipairs({ 356, 926 }) do local t = Tex(f, "glow_soft", "BACKGROUND", -7, { 1, 0.45, 0.15 }, 0.5, true); t:SetSize(330, 330); At(t, f, x, 322); f.fire[i] = t end
    f.beam = Tex(f, "ldm_beam", "BACKGROUND", -6, { 0.45, 1, 0.8 }, 0.9, true); f.beam:SetSize(560, 560); At(f.beam, f, 640, 420)
    f.shadow = f:CreateTexture(nil, "BACKGROUND", nil, -5); f.shadow:SetVertexColor(0, 0, 0, 0.6)
    -- 모형 (떠다니는 묶음)
    local m = CreateFrame("Frame", nil, f); m:SetSize(10, 10); m:EnableMouse(false); f.m = m; At(m, f, 640, 345)
    m.rim = m:CreateTexture(nil, "BACKGROUND", nil, 1); m.rim:SetVertexColor(1, 0.43, 0.65, 0.8); m.rim:SetPoint("CENTER")
    m.art = m:CreateTexture(nil, "BACKGROUND", nil, 2); m.art:SetPoint("CENTER")
    m.line = CreateFrame("Frame", nil, m); m.line:SetSize(10, 10); m.line:SetPoint("CENTER"); m.line:SetFrameLevel(m:GetFrameLevel() + 2); m.line:EnableMouse(false); m.ln = {}
    m.pin = CreateFrame("Frame", nil, m); m.pin:SetSize(10, 10); m.pin:SetPoint("CENTER"); m.pin:SetFrameLevel(m:GetFrameLevel() + 4); m.pin:EnableMouse(false); m.pn = {}; m.tg = {}
    -- 미리 가보기: 내 표시 · 지금 할 일 · 막대 · 단추
    m.ws = {}
    m.me = CreateFrame("Frame", nil, m); m.me:SetSize(34, 34); m.me:SetFrameLevel(m:GetFrameLevel() + 6); m.me:EnableMouse(false); m.me:Hide()
    m.me.g = Tex(m.me, "glow_soft", "BACKGROUND", 0, { 1, 0.55, 0.2 }, 0.8, true); m.me.g:SetPoint("CENTER"); m.me.g:SetSize(76, 76)
    m.me.a = Tex(m.me, "circle", "BACKGROUND", 1, { 1, 0.94, 0.91 }, 1); m.me.a:SetAllPoints()
    m.me.b = Tex(m.me, "circle", "BACKGROUND", 2, { 1, 0.48, 0.1 }, 1); m.me.b:SetPoint("TOPLEFT", 2, -2); m.me.b:SetPoint("BOTTOMRIGHT", -2, 2)
    m.me.t = FS(m.me, 18, { 1, 1, 1 }, "CENTER"); m.me.t:SetPoint("CENTER"); m.me.t:SetText(KO() and "나" or "Me")
    if m.CreateMaskTexture and m.art.AddMaskTexture then
        m.mask = m:CreateMaskTexture(); m.mask:SetTexture(MEDIA .. "easy_mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); m.mask:SetSize(660, 440); m.mask:SetPoint("CENTER", m, "CENTER"); m.masked = false
    end
    m.dk = Tex(m, "glow_soft", "BACKGROUND", 0, { 0.05, 0.02, 0.03 }, 0.95); m.dk:SetSize(900, 640); m.dk:SetPoint("CENTER"); m.dk:Hide()
    f.go = Btn(f, 240, 40); At(f.go, f, 640, 604); f.go.t = FS(f.go, 24, MINT, "CENTER"); f.go.t:SetPoint("CENTER"); f.go.t:SetText("▶  " .. L("미리 가보기"))
    f.go:SetScript("OnClick", function() WalkStart() end)
    f.go:SetScript("OnEnter", function(s) s.t:SetTextColor(1, 1, 1); GameTooltip:SetOwner(s, "ANCHOR_TOP"); GameTooltip:SetText(L("미리 가보기"), 1, 0.84, 0.88); GameTooltip:AddLine(L("고른 길을 표시가 처음부터 끝까지 걸어가며 할 일을 보여줘요"), 1, 1, 1, true); GameTooltip:Show() end)
    f.go:SetScript("OnLeave", function(s) GameTooltip:Hide(); s.t:SetTextColor(MINT[1], MINT[2], MINT[3]) end)
    local w = CreateFrame("Frame", nil, f); w:SetAllPoints(); w:EnableMouse(false); w:SetFrameLevel(f:GetFrameLevel() + 12); w:Hide(); f.w = w
    w.now = FS(w, 32, MINT, "CENTER"); At(w.now, f, 640, 616)
    w.nx = FS(w, 18, TX, "CENTER"); At(w.nx, f, 640, 652); w.nx:SetWidth(900); w.nx:SetWordWrap(false)
    w.hit = Btn(w, 560, 400); At(w.hit, f, 640, 345); w.hit:SetScript("OnClick", function() if pv then pv.big = not pv.big or nil; f.born = 0.35; Paint() end end)
    local bar = Btn(w, 880, 34); At(bar, f, 640, 700); w.bar = bar; w.dot = {}
    bar.a = bar:CreateTexture(nil, "BACKGROUND"); bar.a:SetColorTexture(0.35, 0.29, 0.3, 1); bar.a:SetPoint("LEFT"); bar.a:SetSize(880, 4)
    bar.b = bar:CreateTexture(nil, "BORDER"); bar.b:SetColorTexture(MINT[1], MINT[2], MINT[3], 1); bar.b:SetPoint("LEFT"); bar.b:SetSize(1, 4)
    bar.k = Tex(bar, "circle", "OVERLAY", 2, { 1, 0.48, 0.1 }, 1); bar.k:SetSize(18, 18)
    bar:RegisterForClicks("LeftButtonUp")
    bar:SetScript("OnMouseDown", function(s) s.drag = true end); bar:SetScript("OnMouseUp", function(s) s.drag = nil end); bar:SetScript("OnHide", function(s) s.drag = nil end)
    w.bt = {}
    for i, q in ipairs({
        { "처음부터", DIM, function() pv.play = true; WalkTo(0, 1) end },
        { "멈추기", TX, function() if pv.at >= pv.total then pv.play = true; WalkTo(0, 1) else pv.play = not pv.play; WalkMove(true) end end },
        { "크게 보기", TX, function() pv.big = not pv.big or nil; f.born = 0.35; Paint() end },
        { "빠르기 x%d", DIM, function() pv.spd = pv.spd % #SPD + 1; WalkMove(true) end },
        { "그만 보기", PINK, function() WalkStop() end },
    }) do
        local b = Btn(w, 140, 34); At(b, f, 640 + (i - 3) * 156, 744); b.t = FS(b, 19, q[2], "CENTER"); b.t:SetPoint("CENTER"); b.t:SetText(L(q[1])); b.c = q[2]
        b:SetScript("OnClick", function() if pv then q[3]() end end)
        b:SetScript("OnEnter", function(s) s.t:SetTextColor(1, 1, 1) end); b:SetScript("OnLeave", function(s) s.t:SetTextColor(s.c[1], s.c[2], s.c[3]) end)
        w.bt[i] = b
    end
    -- 제목
    f.title = FS(f, 50, { 1, 0.95, 0.93 }, "CENTER"); At(f.title, f, 640, 50)
    f.sub = FS(f, 19, PINK, "CENTER"); At(f.sub, f, 640, 90)
    for _, s in ipairs({ -1, 1 }) do
        local t = f:CreateTexture(nil, "ARTWORK"); t:SetColorTexture(PINK[1], PINK[2], PINK[3], 0.6); t:SetSize(120, 1); At(t, f, 640 + s * 215, 90)
        local d = Tex(f, "ldm_dia", "ARTWORK", 0, GOLD, 1); d:SetSize(11, 11); At(d, f, 640 + s * 276, 90)
    end
    -- 왼쪽
    f.left = {}; f.lh = FS(f, 18, DIM); At(f.lh, f, 58, 186, "LEFT"); f.lh2 = FS(f, 18, DIM)
    f.step = {}
    for i, s in ipairs(SIZE) do
        local r = CreateFrame("Frame", nil, f); r:SetSize(250, 30); At(r, f, 46, 392 + (i - 1) * 40, "TOPLEFT"); r.t = FS(r, 18, TX); r.t:SetPoint("LEFT", 12, 0); r.t:SetText(L(s[2]))
        r.v = FS(r, 18, MINT, "CENTER"); r.v:SetPoint("CENTER", r, "LEFT", 176, 0)
        for _, q in ipairs({ -1, 1 }) do
            local b = Btn(r, 30, 30); b:SetPoint("CENTER", r, "LEFT", 176 + q * 42, 0); b.t = FS(b, 24, PINK, "CENTER"); b.t:SetPoint("CENTER"); b.t:SetText(q < 0 and "-" or "+")
            b:SetScript("OnClick", function() DB()[s[1]] = math.max(s[4], math.min(s[5], (tonumber(DB()[s[1]]) or s[3]) + q * s[6])); Go(); Paint() end)
        end
        r.s = s; f.step[i] = r
    end
    f.foot = FS(f, 14, DIM); At(f.foot, f, 58, 524, "LEFT"); f.foot:SetText(L("Shift + 끌기 = 지도 옮기기 · Ctrl + 휠 = 크기"))
    f.pv = Btn(f, 220, 30); At(f.pv, f, 46, 544, "TOPLEFT"); f.pv.t = FS(f.pv, 19, PINK); f.pv.t:SetPoint("LEFT", 12, 0)
    f.pv:SetScript("OnClick", function() if _G.LeelMap_OverPreview then _G.LeelMap_OverPreview(Preview() == nil and cur or nil) end; Paint() end)
    -- 설정 · 닫기
    f.gear = Btn(f, 120, 34); At(f.gear, f, 72, 30, "TOPLEFT"); f.gear.t = FS(f.gear, 19, DIM); f.gear.t:SetPoint("LEFT", 12, 0)
    f.gear:SetScript("OnClick", function() mode = mode == "set" and "way" or "set"; pv = nil; Paint() end)
    f.gear:SetScript("OnEnter", function(s) s.t:SetTextColor(1, 1, 1) end); f.gear:SetScript("OnLeave", function(s) s.t:SetTextColor(DIM[1], DIM[2], DIM[3]) end)
    local x = Btn(f, 40, 40); At(x, f, 1196, 48); x.t = FS(x, 24, DIM, "CENTER"); x.t:SetPoint("CENTER"); x.t:SetText("X"); x:SetScript("OnClick", function() f:Hide() end)
    x:SetScript("OnEnter", function(s) s.t:SetTextColor(1, 1, 1) end); x:SetScript("OnLeave", function(s) s.t:SetTextColor(DIM[1], DIM[2], DIM[3]) end)
    -- 왼쪽 위: 던전 · 공격대
    f.tab = {}
    for i, q in ipairs({ { "party", "던전" }, { "raid", "공격대" } }) do
        local b = Btn(f, 60, 40); b.k = q[1]; b.g = Tex(b, "glow_soft", "BACKGROUND", 0, MINT, 0.32, true); b.g:SetPoint("CENTER", 0, 0)
        b.t = FS(b, 26, DIM, "CENTER"); b.t:SetPoint("CENTER"); b.t:SetText(L(q[2])); local w = b.t:GetStringWidth() or 0; w = math.max(40, w > 0 and w or 60); b:SetSize(w + 12, 40)
        b.g:SetSize(w * 2, 64); b.u = b:CreateTexture(nil, "ARTWORK"); b.u:SetColorTexture(MINT[1], MINT[2], MINT[3], 1); b.u:SetSize(w, 2); b.u:SetPoint("BOTTOM", 0, 0)
        if i == 1 then At(b, f, 52, 106, "TOPLEFT") else b:SetPoint("LEFT", f.tab[1], "RIGHT", 10, 0) end
        b:SetScript("OnClick", function(s) Section(s.k) end)
        b:SetScript("OnEnter", function(s) if s.k ~= sec then s.t:SetTextColor(1, 1, 1) end end); b:SetScript("OnLeave", function(s) local c = s.k == sec and MINT or DIM; s.t:SetTextColor(c[1], c[2], c[3]) end)
        f.tab[i] = b
    end
    -- 오른쪽 우두머리
    f.rh = FS(f, 18, DIM, "RIGHT"); At(f.rh, f, 1222, 186, "RIGHT"); f.rh:SetText(L("우두머리"))
    f.boss = {}
    for i = 1, NB do
        local b = Btn(f, 300, 27); At(b, f, 1222, 206 + (i - 1) * 27, "TOPRIGHT"); b.n = FS(b, 18, GOLD, "RIGHT"); b.n:SetPoint("RIGHT"); b.t = FS(b, 18, TX, "RIGHT"); b.t:SetPoint("RIGHT", -32, 0); b.t:SetWidth(262); b.t:SetWordWrap(false)
        b.cut = b:CreateTexture(nil, "OVERLAY"); b.cut:SetColorTexture(0.7, 0.6, 0.6, 0.9); b.cut:SetHeight(1.5); b.cut:SetPoint("RIGHT", -32, 0)
        b:SetScript("OnEnter", function(s) if pv then s.t:SetTextColor(1, 1, 1) return end; if not s.skip then s.t:SetTextColor(1, 1, 1) end; if s.s then GameTooltip:SetOwner(s, "ANCHOR_LEFT"); GameTooltip:SetText(KO() and s.s[5] or s.s[6], 1, 0.84, 0.88); local n = KO() and s.s[7] or s.s[8]; if n and n ~= "" then GameTooltip:AddLine(n, 1, 1, 1, true) end; GameTooltip:AddLine(s.skip and L("누르면 다시 넣기") or L("누르면 건너뛰기"), 0.55, 1, 0.83); GameTooltip:Show() end end)
        b:SetScript("OnLeave", function() GameTooltip:Hide(); if f:IsShown() then Paint(true) end end)
        b:SetScript("OnClick", function(s)
            if pv then if s.no then WalkStep(s.no - pv.no) end return end
            local bs = M.DX.Bosses(M.RouteOf(cur)); local db = DB(); db.skip = db.skip or {}; local a = db.skip[cur] or {}
            a[s.s[6]] = not a[s.s[6]] or nil; local n = 0; for _ in pairs(a) do n = n + 1 end
            if n >= #bs then a[s.s[6]] = nil return end
            db.skip[cur] = next(a) and a or nil; db.pickBy = db.pickBy or {}; if db.pickBy[cur] ~= "trib" then db.pickBy[cur] = next(a) and "own" or "all" end
            Go(); Paint()
        end)
        f.boss[i] = b
    end
    f.pg = FS(f, 15, DIM, "RIGHT"); At(f.pg, f, 1222, 214 + NB * 27, "RIGHT")
    local bw = CreateFrame("Frame", nil, f); bw:SetSize(320, NB * 27 + 20); At(bw, f, 1232, 196, "TOPRIGHT"); bw:EnableMouseWheel(true)
    bw:SetScript("OnMouseWheel", function(_, d) if pv then WalkStep(-d) return end; local n = #M.DX.Bosses(M.RouteOf(cur)); boff = math.max(0, math.min(math.max(0, n - NB), boff - d * 4)); Paint(true) end)
    -- 아래 모형 줄
    f.car = {}
    for i = -3, 3 do
        local c = Btn(f, 150, 124); At(c, f, 640 + i * 158, 718); c.i = i
        c.rim = c:CreateTexture(nil, "BACKGROUND", nil, 1); c.rim:SetPoint("CENTER", 0, 20); c.rim:SetVertexColor(MINT[1], MINT[2], MINT[3], 1)
        c.art = c:CreateTexture(nil, "ARTWORK"); c.art:SetPoint("CENTER", 0, 20)
        c.t = FS(c, i == 0 and 19 or 16, i == 0 and MINT or DIM, "CENTER"); c.t:SetPoint("CENTER", c, "BOTTOM", 0, 16); c.t:SetWidth(154); c.t:SetWordWrap(false)
        c.no = FS(c, 15, { 0.6, 0.53, 0.54 }, "CENTER"); c.no:SetPoint("CENTER", 0, 20); c.no:SetText(L("준비 중"))
        c:SetScript("OnEnter", function(s) if s.soon then return end; if s.i ~= 0 then s.art:SetVertexColor(1, 1, 1); s.t:SetTextColor(1, 1, 1) end end)
        c:SetScript("OnLeave", function(s) if s.soon then return end; if s.i ~= 0 then s.art:SetVertexColor(0.6, 0.6, 0.6); s.t:SetTextColor(DIM[1], DIM[2], DIM[3]) end end)
        c:SetScript("OnClick", function(s) if s.i ~= 0 and s.d and not s.soon then Choose(s.d.key) end end)
        f.car[#f.car + 1] = c
    end
    f.arrow = {}
    for _, s in ipairs({ -1, 1 }) do
        local b = Btn(f, 60, 80); f.arrow[#f.arrow + 1] = b; At(b, f, 640 + s * 566, 704); b.t = FS(b, 40, PINK, "CENTER"); b.t:SetPoint("CENTER"); b.t:SetText(s < 0 and "<" or ">"); b:SetScript("OnClick", function() if pv then WalkStep(s) else Step(s) end end)
        b:SetScript("OnEnter", function(q) q.t:SetTextColor(1, 1, 1) end); b:SetScript("OnLeave", function(q) q.t:SetTextColor(PINK[1], PINK[2], PINK[3]) end)
    end
    local cw = CreateFrame("Frame", nil, f); cw:SetSize(1100, 140); At(cw, f, 640, 718); cw:EnableMouseWheel(true); cw:SetFrameLevel(f:GetFrameLevel()); cw:SetScript("OnMouseWheel", function(_, d) if pv then WalkStep(-d) else Step(-d) end end)
    -- 움직임: 모형은 천천히 떠다니고 · 탁자 빛은 숨 쉬고 · 횃불은 일렁여요
    local t = 0; f.born = 0
    f:SetScript("OnUpdate", function(_, el)
        t = t + el; f.born = math.min(1, (f.born or 1) + el * 3.2)
        local e = 1 - (1 - f.born) ^ 3
        At(f.m, f, 640, 345 - math.sin(t * 1.1) * 6 + (1 - e) * 46); f.m:SetAlpha(e)
        f.beam:SetAlpha(0.78 + math.sin(t * 1.7) * 0.16); f.shadow:SetAlpha(0.5 * e + math.sin(t * 1.1) * 0.04)
        for i, q in ipairs(f.gem) do q:SetAlpha(0.42 + math.sin(t * 1.6 + i * 0.8) * 0.16) end
        for i, q in ipairs(f.fire) do q:SetAlpha(0.42 + math.sin(t * 9 + i * 2) * 0.05 + math.sin(t * 5.3 + i) * 0.08) end
        if not pv then return end
        f.m.me.g:SetAlpha(0.6 + math.sin(t * 4) * 0.25)
        local bar = f.w.bar
        if bar.drag then
            local x, l = GetCursorPosition(), bar:GetLeft()
            if x and l then WalkTo((x / bar:GetEffectiveScale() - l) / 880 * pv.total) end
            return
        end
        if not pv.play then return end
        if pv.hold > 0 then pv.hold = pv.hold - el return end
        local q = pv.todo[pv.no]
        local to = pv.at + math.min(el, 0.1) * 55 * SPD[pv.spd] * (pv.big and 0.6 or 1)
        if q and to >= q[1] then          -- 할 일 자리: 잠깐 서요 (우두머리는 조금 더)
            to = q[1]
            if pv.at >= q[1] - 0.01 or not q[3] then pv.no = math.min(#pv.todo, pv.no + 1); pv.hold = q[3] and 0 or 0.25 else pv.hold = 1.4 / SPD[pv.spd] end
        end
        pv.at = math.min(pv.total, to)
        if pv.at >= pv.total then pv.play = false end
        local fl = WalkSpot()
        if fl ~= floor then floor = fl; f.born = 0.35; Paint() else WalkMove() end
    end)
end

-- 가운데 모형: 그림 · 길 · 우두머리 번호
PaintModel = function(d)
    local m, fl = f.m, floor
    local g = M.ModelArt(fl)
    for _, l in ipairs(m.ln) do l:Hide() end
    for _, p in ipairs(m.pn) do p:Hide() end
    for _, p in ipairs(m.tg) do p:Hide() end
    m.art:SetShown(g ~= nil); m.rim:SetShown(g ~= nil); f.shadow:SetShown(g ~= nil)
    if not g then return end
    local S = math.min(540 / g[2], 400 / g[3]) * (pv and pv.big and BIG or 1)
    local w, h = g[2] * S, g[3] * S
    m.art:SetTexture(MEDIA .. g[1]); m.art:SetSize(w, h)
    local big = pv and pv.big or false
    if m.mask and m.masked ~= big then m.masked = big; if big then m.art:AddMaskTexture(m.mask) else m.art:RemoveMaskTexture(m.mask) end end
    m.rim:SetShown(not big); m.dk:SetShown(big)
    for _, o in ipairs({ m.art, m.rim, m.line, m.pin }) do o:ClearAllPoints(); o:SetPoint("CENTER", m, "CENTER", 0, 0) end
    m.me:SetShown(pv ~= nil)
    for _, q in ipairs(m.ws) do for _, l in ipairs(q) do l:Hide() end end
    Sil(m.rim, g[1]); m.rim:SetSize(w * 128 / 104, h * 128 / 104)
    f.shadow:SetTexture(MEDIA .. "glow_soft"); f.shadow:SetSize(math.max(300, math.min(570, w * 1.05)), 150); At(f.shadow, f, 640, 566)
    local function P(x, y) local X, Y = M.ModelXY(fl, g, x, y); return (X - g[2] / 2) * S, (g[3] / 2 - Y) * S end
    local n, route = 0, M.RouteOf(cur)
    local function Line(x1, y1, x2, y2)
        for k = 1, 3 do
            n = n + 1
            local l = m.ln[n]; if not l then l = m.line:CreateLine(nil, "ARTWORK"); m.ln[n] = l end
            l:SetDrawLayer("ARTWORK", k); l:SetThickness(k == 1 and 15 or k == 2 and 5.5 or 2.6)
            if k == 1 then l:SetTexture(MEDIA .. "glowline"); l:SetVertexColor(0.24, 1, 0.72, 0.6); l:SetBlendMode("ADD") elseif k == 2 then l:SetColorTexture(0.03, 0.2, 0.15, 1); l:SetBlendMode("BLEND") else l:SetColorTexture(MINT[1], MINT[2], MINT[3], 1); l:SetBlendMode("BLEND") end
            l:SetStartPoint("CENTER", m.line, x1, y1); l:SetEndPoint("CENTER", m.line, x2, y2); l:Show()
        end
    end
    if pv then PaintWalk(P) end
    local seen = {}
    for _, lg in ipairs(not pv and M.OverLegs(cur, route) or {}) do if lg.floor == fl then
        local px, py
        for j = 1, #lg.pts - 1, 2 do
            local x, y = P(lg.pts[j] * 1002, lg.pts[j + 1] * 668)
            if px and (x - px) ^ 2 + (y - py) ^ 2 > 9 then
                local id = ("%d,%d,%d,%d"):format(px, py, x, y); if not seen[id] and n < 1500 then seen[id] = true; Line(px, py, x, y) end
                px, py = x, y
            elseif not px then px, py = x, y end
        end
    end end
    -- 다른 층으로 넘어가는 자리 (누르면 그 층)
    do
        local legs, k, no, put = not pv and M.OverLegs(cur, route) or {}, 0, {}, {}
        for i, id in ipairs(d.floors) do no[id] = i end
        for i, lg in ipairs(legs) do
            local nx = legs[i + 1]
            if lg.floor == fl and nx and nx.floor ~= fl and no[nx.floor] then
                local x, y = P(lg.pts[#lg.pts - 1] * 1002, lg.pts[#lg.pts] * 668)
                local near; for _, q in ipairs(put) do if q[3] == nx.floor and (q[1] - x) ^ 2 + (q[2] - y) ^ 2 < 900 then near = true end end
                if not near then
                    put[#put + 1] = { x, y, nx.floor }; k = k + 1
                    local b = m.tg[k]
                    if not b then
                        b = CreateFrame("Button", nil, m.pin); b:SetSize(74, 24); m.tg[k] = b
                        b.e = Tex(b, "pill22", "BACKGROUND", 0, MINT, 1); b.e:SetAllPoints()
                        b.g = Tex(b, "pill22", "BACKGROUND", 1, { 0.03, 0.14, 0.11 }, 1); b.g:SetPoint("TOPLEFT", 1.5, -1.5); b.g:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
                        b.t = FS(b, 15, MINT, "CENTER"); b.t:SetPoint("CENTER")
                        b:SetScript("OnClick", function(q) floor = q.to; f.born = 0.35; Paint() end)
                    end
                    b.to = nx.floor; b.t:SetText((L("%d층으로")):format(no[nx.floor])); b:ClearAllPoints(); 
                    local best, bd = y - 24, -1       -- 우두머리 번호를 덜 가리는 쪽
                    for _, o in ipairs({ -24, 24, -46, 46 }) do
                        local md = 50 ^ 2
                        for _, s in ipairs(M.DX.Bosses(route)) do if s[2] == fl then local X, Y = P(s[3] * 1002, s[4] * 668); md = math.min(md, ((X - x) * 0.6) ^ 2 + (Y - y - o) ^ 2) end end
                        if md > bd + 30 then best, bd = y + o, md end
                    end
                    b:SetPoint("CENTER", m.pin, "CENTER", x, best); b:Show()
                end
            end
        end
    end
    local c = 0
    for i, s in ipairs(M.DX.Bosses(route)) do
        if s[2] == fl and not (DB().skip and DB().skip[cur] and DB().skip[cur][s[6]]) then
            c = c + 1
            local p = m.pn[c]
            if not p then
                p = CreateFrame("Frame", nil, m.pin); p:SetSize(28, 28); m.pn[c] = p
                p.a = Tex(p, "circle", "BACKGROUND", 0, { 0.08, 0.03, 0.05 }, 1); p.a:SetPoint("CENTER"); p.a:SetSize(32, 32)
                p.b = Tex(p, "circle", "BACKGROUND", 1, GOLD, 1); p.b:SetPoint("CENTER"); p.b:SetSize(28, 28)
                p.c = Tex(p, "circle", "BACKGROUND", 2, { 0.48, 0.1, 0.23 }, 1); p.c:SetPoint("CENTER"); p.c:SetSize(24, 24)
                p.t = p:CreateFontString(nil, "OVERLAY"); p.t:SetPoint("CENTER", -1, 0); p.t:SetFont(NUM, 19, "")
            end
            p.t:SetText(i); local x, y = P(s[3] * 1002, s[4] * 668); p.x, p.y, p.en = x, y, s[6]; p.far = nil; p:SetAlpha(1); p.b:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1); p:ClearAllPoints(); p:SetPoint("CENTER", m.pin, "CENTER", x, y); p:Show()
        end
    end
    if pv then WalkMove(true) end
end

-- 미리 가보기: 이 층의 길 (우두머리마다 나눠서 · 지금 갈 길만 밝게)
PaintWalk = function(P)
    local m, n, fl = f.m, 0, floor
    pv.P, pv.seg = P, {}
    local px, py, pd, pb
    local last = 0
    for i, q in ipairs(pv.pts) do
        if q[1] ~= fl then px = nil
        else
            local x, y = P(q[2], q[3])
            if px and pb == q[5] and last == i - 1 then
                if (x - px) ^ 2 + (y - py) ^ 2 > 9 or (pv.pts[i + 1] and (pv.pts[i + 1][1] ~= fl or pv.pts[i + 1][5] ~= q[5])) then
                    if n < 900 then n = n + 1; pv.seg[n] = { px, py, x, y, pd, q[4], q[5] } end
                    px, py, pd = x, y, q[4]
                end
            else px, py, pd, pb = x, y, q[4], q[5] end
            last = i
        end
    end
    for i, g in ipairs(pv.seg) do
        local w = m.ws[i]
        if not w then w = {}; m.ws[i] = w end
        g.w = w
    end
end
local function SegLine(w, k)
    local l = w[k]
    if not l then l = f.m.line:CreateLine(nil, "ARTWORK"); w[k] = l end
    return l
end
-- 한 토막 모양: 1 = 지나온 길 · 2 = 지금 갈 길 · 3 = 나중 길
local function SegPaint(g, st, a)
    if g.st == st and g.al == a then return end
    g.st, g.al = st, a
    local z = pv.big and 1.7 or 1
    for k = 1, 3 do if g.w[k] then g.w[k]:SetShown(a > 0 and (k == 1 or st == 2)) end end
    if a <= 0 then return end
    for k = 1, st == 2 and 3 or 1 do
        local l = SegLine(g.w, k)
        l:SetDrawLayer("ARTWORK", st == 2 and 3 - k + 2 or st == 1 and 1 or 0)
        if k == 1 then
            l:SetThickness((st == 2 and 2.8 or 1.8) * z)
            if st == 2 then l:SetColorTexture(MINT[1], MINT[2], MINT[3], a) elseif st == 1 then l:SetColorTexture(0.9, 0.86, 0.84, 0.75 * a) else l:SetColorTexture(MINT[1] * 0.8, MINT[2] * 0.8, MINT[3] * 0.8, 0.28 * a) end
        elseif k == 2 then l:SetThickness(5.8 * z); l:SetColorTexture(0.03, 0.2, 0.15, a)
        else l:SetThickness(15 * z); l:SetTexture(MEDIA .. "glowline"); l:SetVertexColor(0.24, 1, 0.72, 0.55 * a); l:SetBlendMode("ADD") end
        l:SetStartPoint("CENTER", f.m.line, g[1], g[2]); l:SetEndPoint("CENTER", f.m.line, g[3], g[4]); l:Show()
    end
end
WalkMove = function(all)
    local m, w = f.m, f.w
    local fl, x, y = WalkSpot()
    if fl ~= floor or not pv.P then return end
    x, y = pv.P(x, y)
    local ox, oy = 0, 0
    if pv.big then ox, oy = -x, -y end
    for _, o in ipairs({ m.art, m.line, m.pin }) do o:SetPoint("CENTER", m, "CENTER", ox, oy) end
    m.me:ClearAllPoints(); m.me:SetPoint("CENTER", m, "CENTER", x + ox, y + oy); local z = pv.big and 40 or 32; m.me:SetSize(z, z)
    local leg = pv.pts[pv.i + 1][5]; if pv.at <= pv.pts[pv.i][4] then leg = pv.pts[pv.i][5] end
    local function Fade(X, Y)          -- 크게 볼 때: 그림이 흐려지는 가장자리에서 길도 같이 사라져요
        if not pv.big then return 1 end
        local k = math.min((300 - math.abs(X + ox)) / 50, (196 - math.abs(Y + oy)) / 40)
        return math.floor(math.max(0, math.min(1, k)) * 5 + 0.5) / 5
    end
    for _, g in ipairs(pv.seg) do
        local st = g[6] <= pv.at + 0.01 and 1 or g[7] <= leg and 2 or 3
        SegPaint(g, st, math.min(Fade(g[1], g[2]), Fade(g[3], g[4])))
    end
    local killed = {}
    for i, q in ipairs(pv.todo) do if q[3] and (i < pv.no or pv.at >= pv.total) then killed[q[3][6]] = true end end
    for _, p in ipairs(m.pn) do if p.en and (p:IsShown() or p.far) then
        local a = Fade(p.x, p.y); p.far = a <= 0 or nil; p:SetAlpha((killed[p.en] and 0.45 or 1) * a)
        local c = killed[p.en] and { 0.5, 0.45, 0.45 } or GOLD; p.b:SetVertexColor(c[1], c[2], c[3], 1)
    end end
    -- 글 · 막대
    local q, nx = pv.todo[pv.no], pv.todo[pv.no + 1]
    local left = math.max(0, q[1] - pv.at)
    local ended = pv.at >= pv.total
    if all or pv.shown ~= pv.no or pv.end0 ~= ended then
        pv.shown, pv.end0 = pv.no, ended
        w.now:SetText(ended and L("끝까지 왔어요") or q[3] and (L("%s 잡기")):format(q[2]) or q[2])
        w.bt[2].t:SetText(ended and L("다시 보기") or pv.play and L("멈추기") or L("이어 가기"))
        w.bt[3].t:SetText(pv.big and L("전체 보기") or L("크게 보기")); w.bt[4].t:SetText((L("빠르기 x%d")):format(SPD[pv.spd]))
        Paint(true)
    end
    local near
    if q[3] and left < 30 then local sh = D.short and D.short[q[3][6]]; near = sh and (KO() and sh[1] or sh[2]) or nil end
    w.nx:SetText(ended and "" or near or (left > 7 and (L("%dm 앞")):format(math.floor(left / 5 + 0.5) * 5) .. (nx and "  ·  " or "") or "") .. (nx and L("다음") .. "  " .. (nx[3] and (L("%s 잡기")):format(nx[2]) or nx[2]) or ""))
    local k = 880 * pv.at / pv.total
    w.bar.b:SetWidth(math.max(1, k)); w.bar.k:ClearAllPoints(); w.bar.k:SetPoint("CENTER", w.bar, "LEFT", k, 0)
    if all then for i, d in ipairs(w.dot) do d:Hide() end end
    for i, s in ipairs(pv.todo) do
        local d = w.dot[i]
        if not d then d = Tex(w.bar, "circle", "ARTWORK", 1); w.dot[i] = d end
        if all then local z = s[3] and 15 or 9; d:SetSize(z, z); d:ClearAllPoints(); d:SetPoint("CENTER", w.bar, "LEFT", 880 * s[1] / pv.total, 0); d:Show() end
        local c = (i < pv.no or ended) and MINT or s[3] and GOLD or { 0.8, 0.74, 0.73 }; d:SetVertexColor(c[1], c[2], c[3], 1)
    end
end

Paint = function(light)
    if not f then return end
    local i0, d = Index(cur); cur = d.key
    if not floor then local r = M.RouteOf(cur); floor = r and r.main and r.main[1] and r.main[1][1] or d.floors[1]; if not M.ModelArt(floor) then floor = d.floors[1] end end
    local bs = M.DX.Bosses(M.RouteOf(cur)); local skip = DB().skip and DB().skip[cur] or {}
    f.w:SetShown(pv ~= nil); f.go:SetShown(not pv and mode == "way" and M.WalkPlan ~= nil)
    for _, c in ipairs(f.car) do c:SetShown(not pv) end
    local can = 0; for _, q in ipairs(List()) do if not q.soon then can = can + 1 end end
    for _, b in ipairs(f.arrow) do b:SetShown(pv ~= nil or can > 1) end
    for _, b in ipairs(f.tab) do local on = b.k == sec; local c = on and MINT or DIM; b:SetShown(mode == "way" and First("raid") ~= nil); b.g:SetShown(on); b.u:SetShown(on); b.t:SetTextColor(c[1], c[2], c[3]) end
    f.rh:SetText(pv and L("할 일") or L("우두머리"))
    if pv then
        local lo = math.max(0, math.min(pv.no - 4, #pv.todo - NB))
        for i, b in ipairs(f.boss) do
            local q = pv.todo[i + lo]; b.s, b.no, b.skip = nil, q and i + lo, nil; b:SetShown(q ~= nil); b.cut:Hide()
            if q then
                local past, on = i + lo < pv.no or pv.at >= pv.total, i + lo == pv.no
                local c = past and { 0.5, 0.45, 0.45 } or on and MINT or q[3] and GOLD or TX
                b.t:SetText(q[3] and (L("%s 잡기")):format(q[2]) or q[2]); b.n:SetText(i + lo); b.t:SetTextColor(c[1], c[2], c[3]); b.n:SetTextColor(c[1], c[2], c[3])
            end
        end
        f.pg:SetText(#pv.todo > NB and ("%d / %d"):format(pv.no, #pv.todo) or "")
        if light then return end
    end
    -- 우두머리
    if not pv then for i, b in ipairs(f.boss) do
        local s = bs[i + boff]; b.s = s; b:SetShown(s ~= nil)
        if s then
            local sk = skip[s[6]] and true or false; b.skip = sk; b.t:SetText(KO() and s[5] or s[6]); b.n:SetText(i + boff)
            local c, g = sk and { 0.47, 0.42, 0.42 } or TX, sk and { 0.47, 0.42, 0.42 } or GOLD; b.t:SetTextColor(c[1], c[2], c[3]); b.n:SetTextColor(g[1], g[2], g[3])
            b.cut:SetShown(sk); b.cut:SetWidth(math.min(262, b.t:GetStringWidth() or 100))
        end
    end end
    if not pv then f.pg:SetText(#bs > NB and ("%d-%d / %d  %s"):format(boff + 1, math.min(#bs, boff + NB), #bs, L("휠")) or "") end
    if light then return end
    f.title:SetText(Name(d))
    f.sub:SetText((d.lv and ((d.lv[1] == d.lv[2] and d.lv[1] or d.lv[1] .. "-" .. d.lv[2]) .. "  ·  ") or "") .. L("우두머리") .. " " .. #bs .. (#d.floors > 1 and "  ·  " .. (L("%d개 층")):format(#d.floors) or ""))
    f.gear.t:SetText(mode == "set" and "< " .. L("돌아가기") or L("설정"))
    for _, b in ipairs(f.left) do b:Hide() end
    for _, r in ipairs(f.step) do r:SetShown(mode == "set"); r.v:SetText((tonumber(DB()[r.s[1]]) or r.s[3]) .. "%") end
    f.foot:SetShown(mode == "set"); f.lh2:Hide()
    f.pv:SetShown(mode == "set" and not In()); f.pv.t:SetText(Preview() and L("화면 미리 보기 끄기") or L("화면에 띄워 보기"))
    local n = 0
    if mode == "set" then
        f.lh:SetText(L("설정"))
        for _, o in ipairs(OPT) do n = n + 1; SetRow(Row(n), 206 + (n - 1) * 42, L(o[2]), nil, DB()[o[1]] ~= false, function() if DB()[o[1]] == false then DB()[o[1]] = nil else DB()[o[1]] = false end; Go(); Paint() end, true) end
    else
        f.lh:SetText(L("길"))
        local ways = D.ways and D.ways[cur]
        local l = { { ko = "전부", tip = "모든 우두머리" } }
        if ways then for _, w in ipairs(ways) do if w.ko then l[#l + 1] = w end end end
        if M.TRIB and M.TRIB[cur] then l[#l + 1] = { ko = "공물 런", trib = true, tip = "우두머리를 살려 두고 왕만 잡는 길" } end
        local by = DB().pickBy and DB().pickBy[cur] or nil
        local def = not by and ways and ways.first or nil
        local two = #l > 4 or #d.floors > 4
        local y = 206
        for _, w in ipairs(l) do
            n = n + 1
            local on = w.trib and by == "trib" or w.id and (def or by) == w.id or not w.id and not w.trib and not def and (by == nil or by == "all") or false
            SetRow(Row(n), y, L(w.ko), not two and w.tip and L(w.tip) or nil, on, function()
                if w.trib then M.DungeonTribSet(cur, true) elseif w.id then if by == "trib" then M.DungeonTribSet(cur, false) end; M.DungeonWaySet(cur, w) else if M.TRIB and M.TRIB[cur] then M.DungeonTribSet(cur, false) end; M.DungeonWaySet(cur, nil); M.DungeonWayAll(cur) end
                floor = nil; Go(); if pv then WalkStart() else Paint() end
            end)
            y = y + (two and 36 or 58)
        end
        if #d.floors > 1 then
            f.lh2:SetText(L("층")); At(f.lh2, f, 58, y + 20, "LEFT"); f.lh2:Show(); y = y + 38
            for i, fl in ipairs(d.floors) do local info = D.floors[fl]; n = n + 1; SetRow(Row(n), y, i .. "  " .. (info and (KO() and info.ko or info.en) or ""), nil, fl == floor, function()
                if pv then          -- 보는 중: 그 층을 지나는 자리로
                    local to; for _, q in ipairs(pv.pts) do if q[1] == fl then if not to or q[4] >= pv.at and to < pv.at then to = q[4] end end end
                    if to then WalkTo(to + 0.5) end return
                end
                floor = fl; f.born = 0.35; Paint()
            end, true); y = y + 30 end
        end
    end
    -- 아래 줄
    local l = List()
    for _, c in ipairs(f.car) do
        -- 일곱 개가 안 되면 돌리지 않고 있는 만큼만
        local q = #l >= #f.car and l[(i0 - 1 + c.i) % #l + 1] or l[i0 + c.i]; c.d, c.soon = q, q and q.soon or nil
        if not q then c:Hide() end
        local g = q and not q.soon and M.ModelArt(q.floors[1]) or nil
        c.no:SetShown(c.soon == true); local k = c.soon and { 0.52, 0.46, 0.47 } or c.i == 0 and MINT or DIM; c.t:SetTextColor(k[1], k[2], k[3])
        c.t:SetText(q and Name(q) or ""); c.art:SetShown(g ~= nil); c.rim:SetShown(g ~= nil and c.i == 0)
        if g then
            local z = c.i == 0 and 1.16 or 0.94; local S = math.min(118 / g[2], 78 / g[3]) * z
            c.art:SetTexture(MEDIA .. g[1]); c.art:SetSize(g[2] * S, g[3] * S); local b = c.i == 0 and 1 or 0.6; c.art:SetVertexColor(b, b, b)
            Sil(c.rim, g[1]); c.rim:SetSize(g[2] * S * 1.25, g[3] * S * 1.25)
        end
    end
    PaintModel(d)
end
function ns.PanelToggle()
    if not ns.db then return end
    if not f then Build() end
    if f:IsShown() then f:Hide() return end
    pv = nil
    local k = In() and M.DX.CurrentKey() or Preview() or cur or DB().panelLast or "blackrockdepths"
    if k ~= cur then cur, floor, boff = k, nil, 0 end
    mode = "way"; f.born = 0; f:Show(); Paint()
end
function _G.LeelMap_Stage() ns.PanelToggle() end
SLASH_LEELMAPSTAGE1 = "/르엘던전맵"; SLASH_LEELMAPSTAGE2 = "/leeldungeonmap"; SLASH_LEELMAPSTAGE3 = "/ldm"
SlashCmdList.LEELMAPSTAGE = function() ns.PanelToggle() end

-- Leel Frame / UI.lua
-- 창 하나 · 탭 3개 (진단 · 점검표 · 프레임 · 밝기)

local ADDON, ns = ...
local C = ns.C
local W, H = 540, 640
local GREEN = { 0.56, 0.82, 0.56 }
local YELLOW = { 1, 0.83, 0.42 }
local GREY = { 0.66, 0.6, 0.58 }
local DARK = { 0.165, 0.125, 0.12 }
local MID = { 0.25, 0.2, 0.19 }

local win, tabs, pages = nil, {}, {}
local cur = 1
local raidView = false

----------------------------------------------------------------------
-- 작은 부품
----------------------------------------------------------------------
local function Text(p, size, color, txt)
    local fs = ns.Font(p, (size or 12) + 1, color or C.tx)   -- 한글이 작으면 뭉개져서 한 칸 크게
    if txt then fs:SetText(txt) end
    return fs
end

local function Btn(p, text, primary, w, h)
    local b = CreateFrame("Button", nil, p)
    b:SetSize(w or 90, h or 24)
    b.bg = ns.RoundRect(b, 7, primary and C.acc or MID, "BACKGROUND")
    b.t = Text(b, 12, primary and C.ink or C.tx, text); b.t:SetPoint("CENTER")
    function b:SetOn(on)
        self.bg:SetColor(on and C.acc or MID)
        local c = on and C.ink or C.tx; self.t:SetTextColor(c[1], c[2], c[3])
    end
    function b:SetLabel(s) self.t:SetText(s); if not w then self:SetWidth(self.t:GetStringWidth() + 22) end end
    if not w then b:SetWidth(b.t:GetStringWidth() + 22) end
    b:SetScript("OnEnter", function(self) if self.tip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(self.tip, 1, 1, 1, true); GameTooltip:Show() end end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

-- 알약 단추 줄: list = { {글자, 값}, ... } · get() · set(v)
local function Seg(p, list, get, set)
    local f = CreateFrame("Frame", nil, p)
    f.b = {}
    local x = 0
    for i, it in ipairs(list) do
        local b = Btn(f, it[1], false, nil, 22)
        b:SetPoint("LEFT", x, 0); x = x + b:GetWidth() + 5
        b:SetScript("OnClick", function() set(it[2]); if ns.Refresh then ns.Refresh() end end)
        f.b[i] = b
    end
    f:SetSize(math.max(1, x - 5), 22)
    function f:Update() local v = get(); for i, it in ipairs(list) do f.b[i]:SetOn(it[2] == v) end end
    return f
end

local function Line(p, y)
    local t = p:CreateTexture(nil, "ARTWORK"); t:SetTexture(ns.WHITE)
    t:SetVertexColor(1, 1, 1, 0.06); t:SetHeight(1)
    t:SetPoint("TOPLEFT", 0, y); t:SetPoint("TOPRIGHT", 0, y)
    return t
end

local function Badge(p, text, color, filled)
    local b = CreateFrame("Button", nil, p); b:SetSize(46, 18)
    b.bg = ns.RoundRect(b, 6, filled and color or DARK, "BACKGROUND")
    b.t = Text(b, 11, filled and C.ink or color, text); b.t:SetPoint("CENTER")
    b:SetScript("OnEnter", function(self) if self.tip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine(self.tip, 1, 1, 1, true); GameTooltip:Show() end end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    function b:Paint(txt, col, fill)
        self.t:SetText(txt); self.bg:SetColor(fill and col or DARK)
        local c = fill and C.ink or col; self.t:SetTextColor(c[1], c[2], c[3])
    end
    return b
end

----------------------------------------------------------------------
-- 탭 1 · 진단
----------------------------------------------------------------------
local ANSWERS = { { "레이드 · 전장", "raid" }, { "도시", "city" }, { "어디서나", "always" }, { "안 버벅여요", "none" } }

local function ResHint(w)
    if w >= 3200 then return "4K → 렌더링 스케일 85% (필요하면 75%)" end
    if w >= 2400 then return "QHD → 100% 먼저 · 모자라면 90%대" end
    return "FHD → 렌더링 스케일 100% 그대로"
end

local function Step(p, y, num, title, src, srcCol)
    local n = CreateFrame("Frame", nil, p); n:SetSize(22, 22); n:SetPoint("TOPLEFT", 0, y)
    ns.RoundRect(n, 11, C.acc, "BACKGROUND")
    local nt = Text(n, 12, C.ink, num); nt:SetPoint("CENTER")
    local t = Text(p, 13, C.tx, title); t:SetPoint("TOPLEFT", 32, y - 2)
    local s = Text(p, 10, srcCol, src); s:SetPoint("LEFT", t, "RIGHT", 6, 0)
    local v = Text(p, 13, C.tx); v:SetPoint("TOPRIGHT", 0, y - 2); v:SetJustifyH("RIGHT")
    local h = Text(p, 11, GREY); h:SetPoint("TOPLEFT", 32, y - 20)
    return v, h
end

local function BuildDiag(p)
    local y = 0
    p.gpu, p.gpuHint = Step(p, y, "1", "그래픽 카드", "게임이 알려 줌", GREEN); y = y - 44
    local vr = CreateFrame("CheckButton", nil, p); vr:SetSize(16, 16); vr:SetPoint("TOPRIGHT", -150, y + 25)
    vr.box = ns.RoundPlate(vr, 4, { 0.06, 0.05, 0.05 }, C.edge)
    vr.ck = Text(vr, 12, C.acc, "v"); vr.ck:SetPoint("CENTER")
    vr.t = Text(vr, 11, GREY, "그래픽 메모리 4GB 이하"); vr.t:SetPoint("LEFT", vr, "RIGHT", 4, 0)
    vr:SetScript("OnClick", function() ns.db.diag.lowVram = not ns.db.diag.lowVram; ns.Refresh() end)
    p.vram = vr
    Line(p, y + 6)
    p.res, p.resHint = Step(p, y, "2", "해상도", "게임이 알려 줌", GREEN); y = y - 44
    Line(p, y + 6)
    Step(p, y, "3", "주로 어디서 버벅여요?", "골라요", YELLOW)
    p.ans = Seg(p, ANSWERS, function() return ns.db.diag.answer end, function(v) ns.db.diag.answer = v; ns.db.tier = nil end)
    p.ans:SetPoint("TOPLEFT", 32, y - 22); y = y - 54
    Line(p, y + 6)
    p.meas, p.measHint = Step(p, y, "4", "30초 측정", "애드온이 재요", { 0.61, 0.77, 1 })
    p.measHint:SetText("평소처럼 돌아다녀 주세요 · 사람 많은 곳이면 더 정확해요")
    local bar = CreateFrame("Frame", nil, p); bar:SetSize(300, 8); bar:SetPoint("TOPLEFT", 32, y - 38)
    ns.RoundRect(bar, 4, MID, "BACKGROUND")
    bar.fill = CreateFrame("Frame", nil, bar); bar.fill:SetPoint("TOPLEFT"); bar.fill:SetPoint("BOTTOMLEFT"); bar.fill:SetWidth(1)
    ns.RoundRect(bar.fill, 4, C.acc, "ARTWORK")
    p.bar = bar
    p.go = Btn(p, "측정 시작", true, 86, 22); p.go:SetPoint("TOPRIGHT", 0, y - 32)
    p.go:SetScript("OnClick", function()
        if ns.Measuring() then return end
        p.go:SetLabel("재는 중…")
        ns.Measure(30, function(frac, fps)
            bar.fill:SetWidth(math.max(1, 300 * math.min(1, frac)))
            p.meas:SetText(("%d fps"):format(fps))
        end, function(r)
            ns.db.diag.result = r
            ns.db.tier = nil
            p.go:SetLabel("다시 재기")
            ns.Refresh()
        end)
    end)
    y = y - 58
    Line(p, y + 6)
    -- 등급 네 칸 (눌러서 직접 골라도 돼요)
    p.tiers = {}
    local tw = (W - 40 - 18) / 4
    for i, key in ipairs(ns.TIER_ORDER) do
        local b = Btn(p, ns.TIER_NAME[key], false, tw, 30)
        b:SetPoint("TOPLEFT", (i - 1) * (tw + 6), y - 4)
        b:SetScript("OnClick", function() ns.db.tier = key; ns.Refresh() end)
        b.tip = "눌러서 이 등급으로 직접 고를 수 있어요"
        p.tiers[key] = b
    end
    y = y - 44
    local why = CreateFrame("Frame", nil, p); why:SetPoint("TOPLEFT", 0, y); why:SetPoint("TOPRIGHT", 0, y); why:SetHeight(96)
    ns.RoundRect(why, 10, DARK, "BACKGROUND")
    p.why = Text(why, 12, C.tx); p.why:SetPoint("TOPLEFT", 12, -10); p.why:SetPoint("TOPRIGHT", -12, -10)
    p.why:SetJustifyH("LEFT"); p.why:SetJustifyV("TOP"); p.why:SetSpacing(4)
    y = y - 106
    p.apply = Btn(p, "이대로 맞추기", true, nil, 28); p.apply:SetPoint("TOPLEFT", 0, y)
    p.apply:SetScript("OnClick", function()
        local r = ns.db.diag.result
        ns.Apply(ns.Tier(), { cap = r and ns.CapFor(r.p20) or nil })
    end)
    p.revert = Btn(p, "되돌리기", false, nil, 28); p.revert:SetPoint("LEFT", p.apply, "RIGHT", 6, 0)
    p.revert:SetScript("OnClick", function() ns.Revert() end)
    p.list = Btn(p, "바뀌는 것 보기", false, nil, 28); p.list:SetPoint("LEFT", p.revert, "RIGHT", 6, 0)
    p.list:SetScript("OnClick", function() ns.ShowTab(2) end)
    p.foot = Text(p, 10, GREY, "전투 중에는 안 바꿔요 · 기준: 넵민중 포에버 그래픽 영상"); p.foot:SetPoint("TOPLEFT", 0, y - 38)
end

local function RefreshDiag(p)
    local d = ns.db.diag
    local name = ns.GPU()
    p.gpu:SetText(name and (name:gsub("NVIDIA ", ""):gsub("GeForce ", "")) or "못 읽음")
    local gs = ns.GpuScore(name)
    p.gpuHint:SetText(gs and ("카드만 보면 " .. ns.TIER_NAME[ns.TIER_ORDER[gs]]) or "카드를 몰라서 측정으로 정해요")
    p.vram.ck:SetShown(d.lowVram and true or false)
    local w, h = ns.Resolution()
    p.res:SetText(("%d×%d"):format(w, h))
    p.resHint:SetText(ResHint(w))
    p.ans:Update()
    local r = d.result
    if not ns.Measuring() then
        if r then
            p.meas:SetText(("평균 %d · |cffffd36b최저 %d|r"):format(r.avg, r.p10))
            p.bar.fill:SetWidth(300); p.go:SetLabel("다시 재기")
        else
            p.meas:SetText(""); p.bar.fill:SetWidth(1); p.go:SetLabel("측정 시작")
        end
    end
    local auto, why = ns.Classify()
    d.tier = auto
    local tier = ns.Tier()
    for k, b in pairs(p.tiers) do b:SetOn(k == tier) end
    local lines = {}
    if ns.db.tier and ns.db.tier ~= auto then
        lines[#lines + 1] = ("|cfff2b3c2%s|r 직접 골랐어요 (진단은 %s)"):format(ns.TIER_NAME[tier], ns.TIER_NAME[auto])
    else
        local nm = ns.TIER_NAME[tier]
        lines[#lines + 1] = ("|cfff2b3c2%s|r%s 봤어요 · %s"):format(nm, ns.Ro(nm), table.concat(why, " · "))
    end
    local t = ns.TIERS[tier]
    local function W2(key) for _, o in ipairs(ns.OPTS) do if o.key == key then return ns.Word(o, ns.ValueOf(o, t[key])) end end end
    lines[#lines + 1] = ("보조 조명 %s · 계산 효과 %s · 그림자 %s · 새 물 %s"):format(W2("light") or "-", W2("compute") or "-", W2("shadow") or "-", W2("pbr") or "-")
    if d.answer == "raid" then
        lines[#lines + 1] = "레이드 · 전장에서만 공격대 그래픽 품질로 그림자 · 계산 효과 · 입자를 한 단계 낮춰요"
    else
        lines[#lines + 1] = "공격대 · 전장 탭은 그림자 · 계산 효과 · 입자를 한 단계 낮게 맞춰 둬요"
    end
    if r and ns.CapFor(r.p20) then lines[#lines + 1] = ("프레임 고정 |cfff2b3c2%d|r 추천 · 창 내리면 30"):format(ns.CapFor(r.p20))
    elseif r then lines[#lines + 1] = "프레임이 60보다 낮게 나와서 고정은 안 해요 · 등급을 낮추는 게 먼저예요" end
    p.why:SetText(table.concat(lines, "\n"))
    local n = ns.Diff(tier, false) + ns.Diff(tier, true)
    p.apply:SetLabel(n > 0 and ("이대로 맞추기 (%d)"):format(n) or "다 맞아요")
    p.revert:SetShown(ns.db.backup ~= nil)
    p.list:ClearAllPoints()
    if ns.db.backup then p.list:SetPoint("LEFT", p.revert, "RIGHT", 6, 0) else p.list:SetPoint("LEFT", p.apply, "RIGHT", 6, 0) end
end

----------------------------------------------------------------------
-- 탭 2 · 점검표
----------------------------------------------------------------------
local GROUP = { "프레임이 크게 갈리는 것", "낮춰도 이득 적음 · 그대로 예쁘게", "꼭 지킬 것" }

local function BuildList(p)
    p.mode = Seg(p, { { "평소", false }, { "공격대 · 전장", true } }, function() return raidView end, function(v) raidView = v end)
    p.mode:SetPoint("TOPLEFT", 0, 0)
    p.tier = Text(p, 11, GREY); p.tier:SetPoint("TOPRIGHT", 0, -4)
    local hc = Text(p, 10, GREY, "지금"); hc:SetPoint("TOPRIGHT", -152, -32)
    local hr = Text(p, 10, GREY, "추천"); hr:SetPoint("TOPRIGHT", -54, -32)
    -- 스크롤 칸
    local clip = CreateFrame("ScrollFrame", nil, p)
    clip:SetPoint("TOPLEFT", 0, -46); clip:SetPoint("BOTTOMRIGHT", 0, 70)
    local body = CreateFrame("Frame", nil, clip); body:SetSize(W - 40, 10)
    clip:SetScrollChild(body)
    clip:EnableMouseWheel(true)
    clip:SetScript("OnMouseWheel", function(self, d)
        local m = math.max(0, body:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(m, self:GetVerticalScroll() - d * 40)))
    end)
    p.clip, p.body, p.rows = clip, body, {}
    p.apply = Btn(p, "추천값으로 맞추기", true, nil, 28); p.apply:SetPoint("BOTTOMLEFT", 0, 34)
    p.apply:SetScript("OnClick", function() local r = ns.db.diag.result; ns.Apply(ns.Tier(), { cap = r and ns.CapFor(r.p20) or nil }) end)
    p.revert = Btn(p, "되돌리기", false, nil, 28); p.revert:SetPoint("LEFT", p.apply, "RIGHT", 6, 0)
    p.revert:SetScript("OnClick", function() ns.Revert() end)
    p.foot = Text(p, 10, GREY, "「바꿈」을 누르면 그 줄만 바꿔요 · 마우스를 올리면 설명"); p.foot:SetPoint("BOTTOMLEFT", 0, 12)
end

local function Row(p, i)
    local r = p.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, p.body); r:SetSize(W - 40, 24)
    r.l = Text(r, 12, C.tx); r.l:SetPoint("LEFT", 0, 0); r.l:SetJustifyH("LEFT")
    r.c = Text(r, 12, GREY); r.c:SetPoint("RIGHT", -152, 0); r.c:SetWidth(92); r.c:SetJustifyH("RIGHT"); r.c:SetWordWrap(false)
    r.r = Text(r, 12, C.tx); r.r:SetPoint("RIGHT", -54, 0); r.r:SetWidth(92); r.r:SetJustifyH("RIGHT"); r.r:SetWordWrap(false)
    r.l:SetWidth(W - 40 - 250)
    r.b = Badge(r, "", GREEN, false); r.b:SetPoint("RIGHT", 0, 0)
    r.line = Line(r, -23)
    p.rows[i] = r
    return r
end

local function RefreshList(p)
    p.mode:Update()
    local tier = ns.Tier()
    p.tier:SetText(("기준 등급: %s"):format(ns.TIER_NAME[tier]))
    local rec = ns.Recommend(tier, raidView)
    local i, y = 0, 0
    local function Put(kind, a, b, c, st, tip, click)
        i = i + 1
        local r = Row(p, i)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, y); r:Show()
        if kind == "head" then
            r.l:SetText("|cffd9b5bd" .. a .. "|r")
            r.c:SetText(""); r.r:SetText(""); r.b:Hide(); r.line:Hide()
            y = y - 24
            return
        end
        r.l:SetText(a); r.c:SetText(b or ""); r.r:SetText(c or ""); r.b:Show(); r.line:Show()
        if st == "ok" then r.b:Paint("맞음", GREEN, false)
        elseif st == "chg" then r.b:Paint("바꿈", C.acc, true)
        else r.b:Paint("직접", YELLOW, false) end
        r.b.tip = tip
        r.b:SetScript("OnClick", click)
        y = y - 24
    end
    for g = 1, 3 do
        local any
        for _, o in ipairs(ns.OPTS) do
            local v = rec[o.key]
            if o.group == g and v and ns.Avail(o, raidView) then
                if not any then Put("head", GROUP[g]); any = true end
                local cv = ns.CVar(o, raidView)
                local now = ns.GetNum(cv)
                local same = now == v
                Put("row", o.label, ns.Word(o, now), ns.Word(o, v), same and "ok" or "chg",
                    (o.hint and (o.hint .. "\n") or "") .. (same and "추천값과 같아요" or "누르면 이 줄만 바꿔요"),
                    (not same) and function() ns.ApplyOne(o, raidView, v) end or nil)
            end
        end
    end
    if not raidView then
        Put("head", "그 밖에")
        for _, e in ipairs(ns.EXTRA) do
            local cv, cw = e.cur()
            local rv, rw = e.rec()
            if rw then
                local st = (rv == nil) and "man" or (cv == rv and "ok" or "chg")
                Put("row", e.label, cw, rw, st, (st == "man" and e.manual) or e.hint or "",
                    st == "chg" and function() if InCombatLockdown() then return end; ns.Backup(); e.set(rv); ns.Refresh() end or nil)
            end
        end
        for _, m in ipairs(ns.Manual()) do
            Put("row", m[1], m[2], m[3], "man", "게임 설정에서 직접 바꿔요 (다시 켜야 해서)\n" .. (m[4] or ""), nil)
        end
    end
    for k = i + 1, #p.rows do p.rows[k]:Hide() end
    p.body:SetHeight(-y + 4)
    local n = ns.Diff(tier, false) + ns.Diff(tier, true)
    p.apply:SetLabel(n > 0 and ("추천값으로 맞추기 (%d)"):format(n) or "다 맞아요")
    p.revert:SetShown(ns.db.backup ~= nil)
end

----------------------------------------------------------------------
-- 탭 3 · 프레임 · 밝기
----------------------------------------------------------------------
local function Stepper(p, y, label, hint, cvar, lo, hi, step, fmt, rec)
    local t = Text(p, 13, C.tx, label); t:SetPoint("TOPLEFT", 0, y)
    local h = Text(p, 11, GREY, hint); h:SetPoint("LEFT", t, "RIGHT", 8, 0)
    local f = CreateFrame("Frame", nil, p); f:SetSize(170, 22); f:SetPoint("TOPRIGHT", 0, y + 3)
    local function setv(v)
        if InCombatLockdown() then return end
        ns.Backup()
        v = math.max(lo, math.min(hi, v))
        ns.Set(cvar, (fmt == "%d%%" or fmt == "%d") and math.floor(v + 0.5) or (math.floor(v * 10 + 0.5) / 10))
        ns.Refresh()
    end
    local minus = Btn(f, "-", false, 24, 22); minus:SetPoint("LEFT", 0, 0)
    f.v = Text(f, 13, C.tx); f.v:SetPoint("LEFT", minus, "RIGHT", 6, 0); f.v:SetWidth(44); f.v:SetJustifyH("CENTER")
    local plus = Btn(f, "+", false, 24, 22); plus:SetPoint("LEFT", f.v, "RIGHT", 6, 0)
    local r = Btn(f, "추천", false, 44, 22); r:SetPoint("LEFT", plus, "RIGHT", 6, 0)
    r.tip = "추천값 " .. (fmt == "%d%%" and ("%d%%"):format(rec) or tostring(rec))
    minus:SetScript("OnClick", function() setv((ns.GetNum(cvar) or lo) - step) end)
    plus:SetScript("OnClick", function() setv((ns.GetNum(cvar) or lo) + step) end)
    r:SetScript("OnClick", function() setv(rec) end)
    f.Update = function()
        local v = ns.GetNum(cvar)
        f.v:SetText(v and fmt:format(v) or "-")
        f:SetShown(v ~= nil); t:SetShown(v ~= nil); h:SetShown(v ~= nil)
    end
    return f
end

local function BuildFps(p)
    local y = 0
    local hd = Text(p, 13, { 0.85, 0.71, 0.74 }, "최대 프레임 고정"); hd:SetPoint("TOPLEFT", 0, y); y = y - 24
    p.capHint = Text(p, 11, GREY); p.capHint:SetPoint("TOPLEFT", 0, y); p.capHint:SetWidth(330); p.capHint:SetJustifyH("LEFT")
    p.capBig = ns.Num(p, 40, C.acc); p.capBig:SetPoint("TOPRIGHT", 0, y + 14)
    y = y - 40
    local caps = { { "80", 80 }, { "100", 100 }, { "120", 120 }, { "140", 140 }, { "끔", 0 } }
    p.cap = Seg(p, caps, function()
        if ns.GetNum("useMaxFPS") ~= 1 then return 0 end
        return ns.GetNum("maxFPS")
    end, function(v)
        if InCombatLockdown() then return end
        ns.Backup()
        if v == 0 then ns.Set("useMaxFPS", 0) else ns.Set("useMaxFPS", 1); ns.Set("maxFPS", v) end
    end)
    p.cap:SetPoint("TOPLEFT", 0, y); y = y - 34
    local bt = Text(p, 13, C.tx, "창 내렸을 때"); bt:SetPoint("TOPLEFT", 0, y - 3)
    local bh = Text(p, 11, GREY, "알트탭 하면 프레임을 줄여 발열 · 전기 아끼기"); bh:SetPoint("TOPLEFT", 0, y - 20)
    p.bk = Seg(p, { { "30", 30 }, { "60", 60 }, { "안 줄임", 0 } }, function()
        if ns.GetNum("useMaxFPSBk") ~= 1 then return 0 end
        return ns.GetNum("maxFPSBk")
    end, function(v)
        if InCombatLockdown() then return end
        ns.Backup()
        if v == 0 then ns.Set("useMaxFPSBk", 0) else ns.Set("useMaxFPSBk", 1); ns.Set("maxFPSBk", v) end
    end)
    p.bk:SetPoint("TOPRIGHT", 0, y); y = y - 48
    Line(p, y + 8)
    local hd2 = Text(p, 13, { 0.85, 0.71, 0.74 }, "어두운 포에버 밝게"); hd2:SetPoint("TOPLEFT", 0, y); y = y - 30
    p.st = {}
    p.st[1] = Stepper(p, y, "대비", "60~70%", "Contrast", 0, 100, 5, "%d%%", 65); y = y - 34
    p.st[2] = Stepper(p, y, "감마", "답답하면 1.1~1.2", "Gamma", 0.3, 2.8, 0.1, "%.1f", 1.1); y = y - 34
    p.st[3] = Stepper(p, y, "빛 번짐", "눈부시면 0.6", "bloomUserMult", 0, 1, 0.2, "%.1f", 0.6); y = y - 40
    Line(p, y + 8)
    local hd3 = Text(p, 13, { 0.85, 0.71, 0.74 }, "그래도 모자라면 (마지막 수단)"); hd3:SetPoint("TOPLEFT", 0, y); y = y - 26
    local rt = Text(p, 13, C.tx, "렌더링 스케일"); rt:SetPoint("TOPLEFT", 0, y - 3)
    p.rsHint = Text(p, 11, GREY); p.rsHint:SetPoint("TOPLEFT", 0, y - 20)
    p.rs = Seg(p, { { "100%", 1 }, { "92%", 0.92 }, { "85%", 0.85 }, { "75%", 0.75 } }, function()
        local v = ns.GetNum("RenderScale") or 1
        for _, c in ipairs({ 1, 0.92, 0.85, 0.75 }) do if math.abs(v - c) < 0.015 then return c end end
        return v
    end, function(v)
        if InCombatLockdown() then return end
        ns.Backup()
        ns.Set("RenderScale", v)
        if v < 1 then ns.Set("ResampleQuality", 3); ns.Set("ResampleSharpness", 0.2) end
    end)
    p.rs:SetPoint("TOPRIGHT", 0, y); y = y - 52
    Line(p, y + 8)
    local mt = Text(p, 13, C.tx, "작은 측정기"); mt:SetPoint("TOPLEFT", 0, y - 3)
    local mh = Text(p, 11, GREY, "화면에 fps · 지연 · 등급 · 끌어서 옮겨요"); mh:SetPoint("TOPLEFT", 0, y - 20)
    p.meter = Seg(p, { { "켬", true }, { "끔", false } }, function() return ns.db.meter and true or false end,
        function(v) ns.db.meter = v; if ns.MeterUpdate then ns.MeterUpdate() end end)
    p.meter:SetPoint("TOPRIGHT", 0, y); y = y - 44
    local zt = Text(p, 13, C.tx, "창 크기"); zt:SetPoint("TOPLEFT", 0, y - 3)
    local zh = Text(p, 11, GREY, "100%가 화면 픽셀에 딱 맞아 가장 또렷해요"); zh:SetPoint("TOPLEFT", 0, y - 20)
    p.zoom = Seg(p, { { "100%", 1 }, { "125%", 1.25 }, { "150%", 1.5 } }, function() return ns.db.zoom or 1 end,
        function(v) ns.db.zoom = v; ns.ApplyScale() end)
    p.zoom:SetPoint("TOPRIGHT", 0, y)
end

local function RefreshFps(p)
    local r = ns.db.diag.result
    if r and not ns.CapFor(r.p20) then
        p.capBig:SetText("")
        p.capHint:SetText(("진단에서 대부분 %d 정도 나왔어요 · 60보다 낮으면 고정보다\n진단 탭에서 등급을 한 단계 낮추는 게 먼저예요"):format(r.p20))
    elseif r then
        local c = ns.CapFor(r.p20)
        p.capBig:SetText(c)
        p.capHint:SetText(("진단에서 대부분 %d 이상 나왔어요 · 조금 낮게 고정하면\n발열 · 팬 소음이 줄고 끊김 체감이 적어요"):format(r.p20))
    else
        p.capBig:SetText("")
        p.capHint:SetText("진단 탭에서 30초 재면 추천해 줘요\n평소 꾸준히 나오는 값으로 80 · 100 · 120 중에서")
    end
    p.cap:Update(); p.bk:Update(); p.rs:Update(); p.meter:Update(); p.zoom:Update()
    for _, s in ipairs(p.st) do s.Update() end
    p.rsHint:SetText(ResHint(ns.Resolution()))
end

----------------------------------------------------------------------
-- 창
----------------------------------------------------------------------
local REFRESH = { RefreshDiag, RefreshList, RefreshFps }

function ns.Refresh()
    if not win or not win:IsShown() then return end
    local ok, err = pcall(REFRESH[cur], pages[cur])
    if not ok then ns.Print("화면 오류: " .. tostring(err)) end
    if ns.MeterUpdate then ns.MeterUpdate() end
end

function ns.ShowTab(i)
    cur = i
    for k, pg in ipairs(pages) do pg:SetShown(k == i); tabs[k]:SetOn(k == i) end
    ns.Refresh()
end

-- 화면 1픽셀 = 창 1칸 (또렷하게) · 창 크기 125 · 150% 는 그 배수
function ns.PixelScale(z)
    local _, h = GetPhysicalScreenSize()
    if not h or h <= 0 then return 1 end
    local base = math.max(1, math.floor(h / 1080 + 0.25))       -- FHD · QHD = 1 · 4K = 2
    local ui = UIParent:GetEffectiveScale()
    if not ui or ui <= 0 then return 1 end
    return (768 / h) * base * (z or (ns.db and ns.db.zoom) or 1) / ui
end
function ns.ApplyScale()
    if win then win:SetScale(ns.PixelScale()) end
    if ns.MeterScale then ns.MeterScale() end
end

local function Build()
    win = CreateFrame("Frame", "LeelFrameWindow", UIParent)
    win:SetSize(W, H); win:SetPoint("CENTER"); win:SetFrameStrata("DIALOG")
    win:SetClampedToScreen(true); win:EnableMouse(true); win:SetMovable(true)
    win:RegisterForDrag("LeftButton"); win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
    ns.RoundPlate(win, 14, { 0.11, 0.08, 0.075, 0.97 }, C.edge)
    tinsert(UISpecialFrames, "LeelFrameWindow")
    local ic = win:CreateTexture(nil, "ARTWORK"); ic:SetTexture(ns.MEDIA .. "icon"); ic:SetSize(34, 34); ic:SetPoint("TOPLEFT", 16, -12)
    local ti = Text(win, 17, C.acc, "Leel Frame"); ti:SetPoint("LEFT", ic, "RIGHT", 8, 2)
    local sub = Text(win, 11, GREY, "르엘 프레임 · 화질과 프레임 둘 다"); sub:SetPoint("LEFT", ti, "RIGHT", 8, -1)
    local x = CreateFrame("Button", nil, win); x:SetSize(24, 24); x:SetPoint("TOPRIGHT", -10, -12)
    x.t = Text(x, 15, C.acc, "x"); x.t:SetPoint("CENTER"); x:SetScript("OnClick", function() win:Hide() end)
    local tx = 20
    for i, name in ipairs({ "진단", "점검표", "프레임 · 밝기" }) do
        local b = Btn(win, name, false, nil, 24)
        b:SetPoint("TOPLEFT", tx, -56); tx = tx + b:GetWidth() + 6
        b:SetScript("OnClick", function() ns.ShowTab(i) end)
        tabs[i] = b
        local pg = CreateFrame("Frame", nil, win)
        pg:SetPoint("TOPLEFT", 20, -96); pg:SetPoint("BOTTOMRIGHT", -20, 14)
        pages[i] = pg
    end
    local sep = win:CreateTexture(nil, "ARTWORK"); sep:SetTexture(ns.WHITE); sep:SetVertexColor(1, 1, 1, 0.08); sep:SetHeight(1)
    sep:SetPoint("TOPLEFT", 20, -86); sep:SetPoint("TOPRIGHT", -20, -86)
    BuildDiag(pages[1]); BuildList(pages[2]); BuildFps(pages[3])
    win:SetScript("OnShow", function() ns.ApplyScale(); ns.Refresh() end)
    win:Hide()
end

function ns.Toggle(tab)
    if not win then Build() end
    if win:IsShown() and not tab then win:Hide(); return end
    win:Show()
    ns.ShowTab(tab or cur)
end
ns.OpenOptions = function() ns.Toggle(3) end

SLASH_LEELFRAME1 = "/lframe"
SLASH_LEELFRAME2 = "/르엘프레임"
SlashCmdList.LEELFRAME = function(msg)
    msg = (msg or ""):lower()
    if msg == "undo" or msg == "되돌리기" then ns.Revert(); return end
    ns.Toggle()
end

-- 설정이 바뀌면 (게임 설정 창에서 바꿔도) 다시 그려요
local ev = CreateFrame("Frame")
ev:RegisterEvent("CVAR_UPDATE")
ev:SetScript("OnEvent", function()
    if win and win:IsShown() and not ev.wait then
        ev.wait = true
        C_Timer.After(0.2, function() ev.wait = nil; ns.Refresh() end)
    end
end)

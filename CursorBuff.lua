-- LeelUI / CursorBuff.lua
-- 버프 고리: 고른 버프(최대 4개)가 켜져 있는 동안 화면에 직업별 모양으로 띄워요
--   모양: 해·달(일월식) · 번개 구슬(소용돌이치는 무기) · 빛 날개(복수) · 룬 고리(비전 작렬)
--         불꽃(열기) · 망치(응징) · 봉인(봉인 분노) · 반짝(1회 발동형) · 아이콘 고리(시간형)
--   전투 밖: 버프 목록을 직접 읽어요 · 전투 중: 포에버가 버프를 숨겨서
--   재사용 대기시간 관리자(/cdm) "추적 중인 강화 효과" 칸에 모양을 붙여 그 칸이 켜질 때 같이 켜져요
--   허브 > 내 창 > 초상화 > 버프 고리 · /르엘버프 = 고르기 창 · /르엘버프시험 = 미리 보기
local _, ns = ...

-- 버프 고리는 지금 쓰지 않아요 (잠금) · 다시 쓰려면 false 로
ns.BUFF_RING_LOCKED = true
if ns.BUFF_RING_LOCKED then return end

do
    local M = ns.MEDIA
    local function Clean(v) if v == nil or ns.IsSecret(v) then return nil end return v end
    local function L(s) return ns.L and ns.L(s) or s end

    ------------------------------------------------------------------
    -- 모양 목록
    ------------------------------------------------------------------
    local STYLES = {
        eclipse = { max = 4, label = "해·달" },
        vortex  = { max = 5, label = "번개 구슬" },
        wings   = { max = 5, label = "빛 날개" },
        rune    = { max = 4, label = "룬 고리" },
        flame   = { max = 3, label = "불꽃" },
        hammer  = { max = 4, label = "망치" },
        seal    = { max = 3, label = "봉인" },
        proc    = { max = 0, label = "반짝" },
        timer   = { max = 0, label = "아이콘 고리" },
    }
    local ORDER = { "eclipse", "vortex", "wings", "rune", "flame", "hammer", "seal", "proc", "timer" }
    ns.BuffRingStyles, ns.BuffRingOrder = STYLES, ORDER
    -- 이름으로 모양 짐작 (한글 · 영어)
    local PRESET = {
        { { "일월식", "eclipse" }, "eclipse" },
        { { "소용돌이치는 무기", "maelstrom" }, "vortex" },
        { { "복수", "vengeance" }, "wings" },
        { { "비전 작렬", "arcane blast" }, "rune" },
        { { "열기", "heating up" }, "flame" },
        { { "응징", "reckoning" }, "hammer" },
        { { "봉인 분노", "unsealed" }, "seal" },
        { { "정신 집중", "clearcasting", "청명의 전조", "omen of clarity", "냉혈", "cold blood", "황혼", "nightfall", "냉정", "presence of mind",
            "미사일 쇄도", "missile barrage", "내면의 집중", "inner focus", "신의 은총", "divine favor" }, "proc" },
    }
    local function GuessStyle(name)
        local n = tostring(name or ""):lower()
        for _, p in ipairs(PRESET) do
            for _, w in ipairs(p[1]) do if n:find(w:lower(), 1, true) then return p[2] end end
        end
        return "timer"
    end
    ns.BuffRingGuessStyle = GuessStyle

    ------------------------------------------------------------------
    -- 저장: ns.db.buffRing.list = { { name, ids = {..}, style, cid, icon, dur }, ... }
    ------------------------------------------------------------------
    local function RingDB()
        if not ns.db then return { list = {} } end
        local r = ns.db.buffRing
        if not r then
            r = { list = {} }
            ns.db.buffRing = r
            -- 예전 설정 옮기기: 이름 목록(기본 일월식) → 칸 하나씩
            local src = ns.db.buffPorList or "일월식"
            for raw in tostring(src):gmatch("[^,]+") do
                local n = raw:gsub("^%s+", ""):gsub("%s+$", "")
                if n ~= "" and n:lower() ~= "eclipse" and #r.list < 4 then
                    local e = { name = n, ids = {}, style = GuessStyle(n) }
                    if e.style == "eclipse" then
                        e.ids = { 408255 }
                        e.cid = ns.db.buffPorCid
                        for id, v in pairs(ns.db.buffPorIds or {}) do
                            if type(v) == "table" and v.name and tostring(v.name):find("일월식", 1, true) then
                                local dup = false; for _, x in ipairs(e.ids) do if x == id then dup = true end end
                                if not dup then e.ids[#e.ids + 1] = id end
                                e.dur = e.dur or v.dur
                            end
                        end
                    end
                    r.list[#r.list + 1] = e
                end
            end
        end
        r.list = r.list or {}
        return r
    end
    ns.BuffRingDB = RingDB
    local function Entries() return RingDB().list end
    local function HasId(e, id) for _, x in ipairs(e.ids or {}) do if x == id then return true end end end
    local function AddId(e, id)
        id = tonumber(id); if not id then return end
        e.ids = e.ids or {}
        if not HasId(e, id) then e.ids[#e.ids + 1] = id end
    end
    local function NameHit(e, n)
        if not n or ns.IsSecret(n) or not e.name then return false end
        return n == e.name or n:find(e.name, 1, true) ~= nil
    end

    ------------------------------------------------------------------
    -- 버프 읽기
    ------------------------------------------------------------------
    local function Locked()
        if C_Secrets and C_Secrets.ShouldAurasBeSecret then
            local ok, r = pcall(C_Secrets.ShouldAurasBeSecret)
            return ok and r == true
        end
    end
    -- 전투 밖: 내 버프를 한 번에 훑어요 (잠겨 있으면 nil)
    local function ScanAll()
        if Locked() then return nil end
        local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
        local out = {}
        for i = 1, 40 do
            local a
            if get then
                local ok, r = pcall(get, "player", i, "HELPFUL")
                if not ok then return nil end
                a = r
            elseif UnitBuff then
                local ok, n, icon, cnt, _, dur, exp, _, _, _, sid = pcall(UnitBuff, "player", i)
                if ok and n then a = { name = n, icon = icon, applications = cnt, duration = dur, expirationTime = exp, spellId = sid } end
            end
            if not a then break end
            out[#out + 1] = a
        end
        return out
    end
    ns.BuffRingScanAll = ScanAll

    -- /cdm 칸
    local VIEWERS = { "BuffIconCooldownViewer", "BuffBarCooldownViewer" }
    local function ViewerItems()
        local out = {}
        for _, vn in ipairs(VIEWERS) do
            local v = _G[vn]
            if v and v.GetItemFrames then
                local ok, items = pcall(v.GetItemFrames, v)
                if ok and type(items) == "table" then for _, it in ipairs(items) do out[#out + 1] = it end end
            end
        end
        return out
    end
    local function CidOf(item)
        local ok, v = pcall(item.GetCooldownID, item)
        if ok and v ~= nil and not ns.IsSecret(v) then return v end
    end
    local function IconOf(item)
        local ok, ic = pcall(item.GetIconTexture, item)
        if not (ok and ic) then return end
        local ok2, t = pcall(ic.GetTexture, ic)
        if ok2 and t ~= nil and not ns.IsSecret(t) then return t end
    end
    local function ItemIds(item)
        local ids = {}
        local function add(v) if v and not ns.IsSecret(v) and tonumber(v) then ids[#ids + 1] = tonumber(v) end end
        local ok, v = pcall(item.GetBaseSpellID, item); if ok then add(v) end
        ok, v = pcall(item.GetSpellID, item); if ok then add(v) end
        local okI, info = pcall(item.GetCooldownInfo, item)
        if okI and type(info) == "table" then
            add(info.spellID); add(info.overrideSpellID)
            if type(info.linkedSpellIDs) == "table" then for _, l in ipairs(info.linkedSpellIDs) do add(l) end end
        end
        return ids
    end
    -- 이 버프의 /cdm 칸 찾기 (번호 → 번호표 → 아이콘 그림 순) · 찾은 칸은 저장 안 하는 표에 (프레임은 저장하면 안 돼요)
    local boundItem = setmetatable({}, { __mode = "k" })
    local function ItemFor(e)
        local items = ViewerItems()
        for _, item in ipairs(items) do
            for _, id in ipairs(ItemIds(item)) do
                local nm = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
                if HasId(e, id) or NameHit(e, nm) then
                    local cid = CidOf(item); if cid then e.cid = cid end
                    local t = IconOf(item); if t then e.icon = e.icon or t end
                    return item
                end
            end
        end
        if e.cid then for _, item in ipairs(items) do if CidOf(item) == e.cid then return item end end end
        local icons = {}
        if e.icon then icons[e.icon] = true end
        for _, id in ipairs(e.ids or {}) do
            local t = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
            if t and not ns.IsSecret(t) then icons[t] = true end
        end
        for _, item in ipairs(items) do
            local t = IconOf(item)
            if t and icons[t] then return item end
        end
        local bi = boundItem[e]
        if bi then
            local t = IconOf(bi)
            if not (t and e.icon and t ~= e.icon) then return bi end
        end
    end
    local function TrackedCids()
        local s = {}
        for _, item in ipairs(ViewerItems()) do local c = CidOf(item); if c then s[c] = true end end
        return s
    end
    ns.BuffRingTrackedCids = TrackedCids

    ------------------------------------------------------------------
    -- 모양 그리기 (모양마다 프레임 하나)
    --   중첩 칸은 상태 막대(최소 i-1 ~ 최대 i): 전투 중 숨김 숫자도 그대로 넣으면 i 이상인 칸만 꽉 차요
    ------------------------------------------------------------------
    local GOLD = { 1, 0.9, 0.55 }
    local function Pip(f, tex, w, h, col, dimCol)
        local bg = f:CreateTexture(nil, "BORDER"); bg:SetTexture(tex); bg:SetSize(w, h)
        local d = dimCol or { 0.22, 0.22, 0.28, 0.85 }
        bg:SetVertexColor(d[1], d[2], d[3], d[4] or 0.85)
        local b = CreateFrame("StatusBar", nil, f)
        b:SetAllPoints(bg); b:SetFrameLevel(f:GetFrameLevel() + 3)
        b:SetStatusBarTexture(tex)
        local tx = b:GetStatusBarTexture(); if tx then tx:SetVertexColor(col[1], col[2], col[3], 1) end
        return { bg = bg, bar = b }
    end
    local function PipAt(p, x, y) p.bg:ClearAllPoints(); p.bg:SetPoint("CENTER", p.bg:GetParent(), "CENTER", x, y) end
    local function TimeBar(f, y, col)
        local back = f:CreateTexture(nil, "BORDER"); back:SetColorTexture(0.12, 0.1, 0.12, 0.85)
        back:SetSize(64, 3); back:SetPoint("CENTER", f, "CENTER", 0, y)
        local b = CreateFrame("StatusBar", nil, f); b:SetAllPoints(back); b:SetFrameLevel(f:GetFrameLevel() + 2)
        b:SetStatusBarTexture(ns.WHITE or "Interface\\Buttons\\WHITE8X8"); b:SetMinMaxValues(0, 1); b:SetValue(1)
        local tx = b:GetStatusBarTexture(); if tx then tx:SetVertexColor(col[1], col[2], col[3], 1) end
        return b
    end
    local BUILD = {}
    BUILD.eclipse = function(f)
        -- 51-K: 해·달 둘레 점선 궤도 · 금빛 작은 해가 충전 수만큼 공전 · 궤도 금빛 호 = 남은 시간
        local R = 36
        local glow = f:CreateTexture(nil, "BACKGROUND"); glow:SetTexture(M .. "soft_glow"); glow:SetBlendMode("ADD")
        glow:SetPoint("CENTER"); glow:SetSize(72, 72); glow:SetVertexColor(1, 0.72, 0.3, 0.45)
        local dots = {}
        for i = 1, 32 do
            local d = f:CreateTexture(nil, "BORDER"); d:SetTexture(M .. "br_orb"); d:SetSize(4.5, 4.5)
            local a = math.pi / 2 - (i - 0.5) / 32 * math.pi * 2
            d:SetPoint("CENTER", f, "CENTER", math.cos(a) * R, math.sin(a) * R)
            dots[i] = d
        end
        local sun = f:CreateTexture(nil, "BORDER", nil, 1); sun:SetTexture(M .. "ecl_sun"); sun:SetSize(32, 32)
        local moon = f:CreateTexture(nil, "ARTWORK"); moon:SetTexture(M .. "ecl_moon"); moon:SetSize(33, 33)
        local flash = f:CreateTexture(nil, "OVERLAY"); flash:SetTexture(M .. "soft_glow"); flash:SetBlendMode("ADD")
        flash:SetSize(20, 20); flash:Hide()
        for i = 1, 4 do
            local p = Pip(f, M .. "ecl_sun", 11, 11, { 1, 0.86, 0.45 }, { 0, 0, 0, 0 })
            local hb = CreateFrame("StatusBar", nil, f); hb:SetSize(17, 17); hb:SetPoint("CENTER", p.bg, "CENTER")
            hb:SetFrameLevel(f:GetFrameLevel() + 2); hb:SetStatusBarTexture(M .. "cur_ring")
            local tx = hb:GetStatusBarTexture(); if tx then tx:SetVertexColor(1, 0.8, 0.4, 0.55) end
            p.halo = hb
            f.pips[i] = p
        end
        f.Anim = function(_, fr, t)
            fr = math.max(0, math.min(1, fr or 1))
            local mx = 3 + 11 * fr   -- 늘 달이 해를 반쯤 가리고, 끝날수록 완전히 덮어요
            sun:ClearAllPoints(); sun:SetPoint("CENTER", f, "CENTER", -4, 0)
            moon:ClearAllPoints(); moon:SetPoint("CENTER", f, "CENTER", -4 + mx, 0)
            flash:ClearAllPoints(); flash:SetPoint("CENTER", f, "CENTER", -14, 9)
            if fr < 0.07 then flash:Show(); flash:SetAlpha(0.6 + 0.4 * math.abs(math.sin(t * 5))) else flash:Hide() end
            glow:SetAlpha(0.3 + 0.5 * fr)
            local lit = fr * 32
            for i = 1, 32 do
                local d = dots[i]
                if i <= lit then d:SetVertexColor(1, 0.8, 0.4, 0.8) else d:SetVertexColor(1, 0.8, 0.4, 0.3) end
            end
            local base = t * 0.9
            for i = 1, 4 do
                local a = base + (i - 1) * math.pi / 2
                PipAt(f.pips[i], math.cos(a) * R, math.sin(a) * R)
            end
        end
        -- 1픽셀씩 뚝뚝 끊기지 않게: 픽셀 격자에 붙이지 않고 부드럽게 움직여요
        local function Smooth(tx) if tx and tx.SetSnapToPixelGrid then tx:SetSnapToPixelGrid(false); tx:SetTexelSnappingBias(0) end end
        Smooth(sun); Smooth(moon); Smooth(flash); Smooth(glow)
        for i = 1, 32 do Smooth(dots[i]) end
        for i = 1, 4 do local p = f.pips[i]; Smooth(p.bg); Smooth(p.bar:GetStatusBarTexture()); Smooth(p.halo:GetStatusBarTexture()) end
        f.Anim(f, 1, 0)
    end
    BUILD.vortex = function(f)
        local glow = f:CreateTexture(nil, "BACKGROUND"); glow:SetTexture(M .. "soft_glow"); glow:SetBlendMode("ADD")
        glow:SetPoint("CENTER"); glow:SetSize(80, 80); glow:SetVertexColor(0.35, 0.75, 1, 0.5)
        local sw = f:CreateTexture(nil, "BORDER"); sw:SetTexture(M .. "br_swirl"); sw:SetPoint("CENTER"); sw:SetSize(62, 62)
        sw:SetVertexColor(0.5, 0.85, 1, 0.9)
        for i = 1, 5 do f.pips[i] = Pip(f, M .. "br_orb", 16, 16, { 0.85, 0.97, 1 }, { 0.14, 0.2, 0.26, 0.9 }) end
        f.time = TimeBar(f, -38, { 0.55, 0.9, 1 })
        f.Anim = function(_, fr, t)
            sw:SetRotation(-t * 2.2)
            for i = 1, 5 do
                local a = (i - 1) / 5 * math.pi * 2 + t * 1.4
                PipAt(f.pips[i], math.cos(a) * 26, math.sin(a) * 26)
            end
        end
    end
    BUILD.wings = function(f)
        local glow = f:CreateTexture(nil, "BACKGROUND"); glow:SetTexture(M .. "soft_glow"); glow:SetBlendMode("ADD")
        glow:SetPoint("CENTER", 0, 4); glow:SetSize(80, 80); glow:SetVertexColor(1, 0.8, 0.35, 0.45)
        for i = 1, 5 do local p = Pip(f, M .. "br_wing" .. i, 64, 64, { 1, 0.93, 0.62 }, { 0.25, 0.21, 0.15, 0.85 }); PipAt(p, 0, 4); f.pips[i] = p end
        f.shield = CreateFrame("Frame", nil, f); f.shield:SetAllPoints(); f.shield:SetFrameLevel(f:GetFrameLevel() + 6)
        local sh = f.shield:CreateTexture(nil, "OVERLAY"); sh:SetTexture(M .. "br_shield"); sh:SetSize(30, 30); sh:SetPoint("CENTER", f, "CENTER", 0, -4)
        f.time = TimeBar(f, -30, { 1, 0.88, 0.5 })
    end
    BUILD.rune = function(f)
        local glow = f:CreateTexture(nil, "BACKGROUND"); glow:SetTexture(M .. "soft_glow"); glow:SetBlendMode("ADD")
        glow:SetPoint("CENTER"); glow:SetSize(70, 70); glow:SetVertexColor(0.7, 0.4, 1, 0.55)
        for i = 1, 4 do local p = Pip(f, M .. "cur_seg" .. i, 60, 60, { 0.94, 0.8, 1 }, { 0.2, 0.15, 0.28, 0.9 }); PipAt(p, 0, 0); f.pips[i] = p end
        local core = f:CreateTexture(nil, "ARTWORK"); core:SetTexture(M .. "br_orb"); core:SetSize(26, 26); core:SetPoint("CENTER")
        core:SetVertexColor(0.85, 0.6, 1, 1)
        f.time = TimeBar(f, -38, { 0.85, 0.6, 1 })
        f.Anim = function(_, fr, t) core:SetSize(24 + 3 * math.sin(t * 4), 24 + 3 * math.sin(t * 4)) end
    end
    BUILD.flame = function(f)
        for i = 1, 3 do local p = Pip(f, M .. "br_flame", 26, 34, { 1, 1, 1 }, { 0.22, 0.15, 0.12, 0.85 }); PipAt(p, -28 + (i - 1) * 28, 2); f.pips[i] = p end
        f.time = TimeBar(f, -26, { 1, 0.6, 0.25 })
        f.Anim = function(_, fr, t)
            for i = 1, 3 do
                local k = 1 + 0.08 * math.sin(t * 11 + i * 1.7)
                f.pips[i].bg:SetSize(26 * k, 34 * k)
            end
        end
    end
    BUILD.hammer = function(f)
        for i = 1, 4 do local p = Pip(f, M .. "br_hammer", 26, 26, { 1, 0.88, 0.54 }, { 0.25, 0.21, 0.15, 0.85 }); PipAt(p, -36 + (i - 1) * 24, 2); f.pips[i] = p end
        f.time = TimeBar(f, -22, { 1, 0.88, 0.5 })
    end
    BUILD.seal = function(f)
        local sizes = { 30, 46, 62 }
        for i = 1, 3 do local p = Pip(f, M .. "cur_ring", sizes[i], sizes[i], { 1, 0.82, 0.42 }, { 0.25, 0.21, 0.15, 0.7 }); PipAt(p, 0, 0); f.pips[i] = p end
        f.time = TimeBar(f, -40, { 1, 0.82, 0.42 })
    end
    BUILD.proc = function(f)
        local ic = f:CreateTexture(nil, "ARTWORK"); ic:SetSize(36, 36); ic:SetPoint("CENTER"); ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        f.icon = ic
        local edge = f:CreateTexture(nil, "BORDER"); edge:SetColorTexture(0.95, 0.7, 0.76, 1); edge:SetPoint("TOPLEFT", ic, -2, 2); edge:SetPoint("BOTTOMRIGHT", ic, 2, -2)
        local glow = f:CreateTexture(nil, "BACKGROUND"); glow:SetTexture(M .. "soft_glow"); glow:SetBlendMode("ADD")
        glow:SetPoint("CENTER"); glow:SetSize(76, 76); glow:SetVertexColor(1, 0.7, 0.8, 0.8)
        local bang = f:CreateFontString(nil, "OVERLAY"); bang:SetFont(ns.NUM or ns.FONT, 16, "OUTLINE"); bang:SetText("!")
        bang:SetPoint("CENTER", ic, "TOPRIGHT", 0, 0); bang:SetTextColor(1, 0.75, 0.82)
        f.Anim = function(_, fr, t) glow:SetAlpha(0.45 + 0.55 * math.abs(math.sin(t * 4))) end
    end
    BUILD.timer = function(f)
        local ic = f:CreateTexture(nil, "ARTWORK"); ic:SetSize(34, 34); ic:SetPoint("CENTER"); ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        f.icon = ic
        local back = f:CreateTexture(nil, "BORDER"); back:SetTexture(M .. "cur_ring"); back:SetSize(60, 60); back:SetPoint("CENTER")
        back:SetVertexColor(0.25, 0.18, 0.18, 0.8)
        local cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
        cd:SetSize(60, 60); cd:SetPoint("CENTER"); cd:SetFrameLevel(f:GetFrameLevel() + 2)
        pcall(cd.SetSwipeTexture, cd, M .. "cur_ring"); pcall(cd.SetSwipeColor, cd, 1, 0.83, 0.42, 1)
        pcall(cd.SetDrawEdge, cd, false); pcall(cd.SetDrawBling, cd, false); pcall(cd.SetHideCountdownNumbers, cd, true)
        f.cd = cd
    end

    local function NewWidget(style, parent)
        local f = CreateFrame("Frame", nil, parent or UIParent)
        f:SetSize(86, 86); f:EnableMouse(false)
        if not parent then f:SetFrameStrata("TOOLTIP"); f:SetFrameLevel(8900) end
        f.pips = {}
        f.style = style
        BUILD[style](f)
        f:Hide()
        return f
    end

    ------------------------------------------------------------------
    -- 상태 (버프마다)
    ------------------------------------------------------------------
    local widgets = {}     -- e → widget
    local states = {}      -- e → { exp, dur, stacks, sapps, proxy, t0 }
    local test
    local hooked = setmetatable({}, { __mode = "k" })
    local function WidgetFor(e)
        if not e.userStyle and e.name then e.style = GuessStyle(e.name) end   -- 직접 안 바꿨으면 이름 따라 (새 모양 목록 반영)
        local w = widgets[e]
        local st = STYLES[e.style] and e.style or "timer"
        if w and w.style ~= st then w:Hide(); w:SetParent(UIParent); w = nil end
        if not w then
            w = NewWidget(st); widgets[e] = w
            w:SetScript("OnShow", function(self)
                local s = states[e]
                if self:GetParent() ~= UIParent and s then
                    local now = GetTime()
                    local alive = (s.carry and s.carry.exp > now) or (s.t0 and e.dur and s.t0 + e.dur > now)
                    if not alive then s.t0 = now end
                end
                self.pop = 0.25
            end)
        end
        return w
    end
    local function Attach(w, item, e)
        if not hooked[item] then
            local okC, cdf = pcall(item.GetCooldownFrame, item)
            if okC and cdf and cdf.SetCooldown then
                hooked[item] = true
                hooksecurefunc(cdf, "SetCooldown", function()
                    -- 스킬을 써서 충전이 줄어도 여기로 와요 → 버프가 아직 남아 있으면 시간을 되감지 않아요
                    local now = GetTime()
                    for ee, ww in pairs(widgets) do
                        local st = states[ee]
                        if ww:GetParent() == item and st then
                            local alive = (st.carry and st.carry.exp > now) or (st.t0 and ee.dur and st.t0 + ee.dur > now)
                            if not alive then st.t0 = now; st.carry = nil end
                        end
                    end
                end)
            end
        end
        if w:GetParent() == item then return end
        w:SetParent(item)
        if w.SetIgnoreParentAlpha then w:SetIgnoreParentAlpha(true) end
        if w.SetIgnoreParentScale then w:SetIgnoreParentScale(true) end
        w:SetFrameStrata("TOOLTIP"); if w.SetFixedFrameStrata then w:SetFixedFrameStrata(true) end
        w:SetFrameLevel(8900)
    end
    local function Detach(w)
        if w:GetParent() == UIParent then return end
        w:SetParent(UIParent)
        if w.SetIgnoreParentAlpha then w:SetIgnoreParentAlpha(false) end
        if w.SetIgnoreParentScale then w:SetIgnoreParentScale(false) end
        w:SetFrameStrata("TOOLTIP"); w:SetFrameLevel(8900)
    end

    -- 한 버프의 지금 상태 → { stacks | sapps, exp, dur, proxy }
    local function FindOne(e, scan)
        local s = states[e] or {}; states[e] = s
        if scan then
            for _, a in ipairs(scan) do
                local sid = Clean(a.spellId)
                if (sid and HasId(e, sid)) or NameHit(e, Clean(a.name)) then
                    if sid then AddId(e, sid) end
                    local dur = Clean(a.duration)
                    if dur and dur > 0 then e.dur = dur end
                    local ic = Clean(a.icon); if ic then e.icon = ic end
                    if not e.name then e.name = Clean(a.name) end
                    local c = { stacks = Clean(a.applications), dur = dur, exp = Clean(a.expirationTime) }
                    if c.exp and c.dur and c.dur > 0 then s.carry = { exp = c.exp, dur = c.dur } end
                    return c
                end
            end
            s.carry = nil
            return nil
        end
        -- 잠김: 번호로 콕 (숨김 버프가 아니면 돼요)
        local g = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
        if g then
            for _, id in ipairs(e.ids or {}) do
                local ok, a = pcall(g, id)
                local d0 = ok and a and Clean(a.duration)
                if ok and a and not (d0 and d0 == 0) then
                    local c = { dur = Clean(a.duration), exp = Clean(a.expirationTime) }
                    c.stacks = Clean(a.applications)
                    if c.stacks == nil and a.applications ~= nil then c.sapps = a.applications end
                    return c
                end
            end
        end
        -- 잠김: /cdm 칸에 붙기
        local okV, item = pcall(ItemFor, e)
        if okV and item then
            boundItem[e] = item
            local c = { proxy = item }
            local okD, ad = pcall(item.GetAuraDataCached, item)
            if okD and type(ad) == "table" then
                c.sapps = ad.applications
                local ex, d = Clean(ad.expirationTime), Clean(ad.duration)
                if ex and d and d > 0 then c.exp, c.dur = ex, d end
            end
            if not c.exp then
                if s.carry and s.carry.exp > GetTime() then c.exp, c.dur = s.carry.exp, s.carry.dur
                elseif s.t0 and e.dur then c.exp, c.dur = s.t0 + e.dur, e.dur end
            end
            return c
        end
    end

    local function SetPips(w, c, style)
        local max = STYLES[style].max
        if max == 0 then return end
        local v
        if c.sapps ~= nil then v = c.sapps
        else
            local n = tonumber(c.stacks) or 0
            v = (n == 0) and max or n   -- 중첩 없는 버프 = 다 켜기
        end
        for i = 1, max do
            local p = w.pips[i]
            if p then
                p.bar:SetMinMaxValues(i - 1, i)
                if not pcall(p.bar.SetValue, p.bar, v) then pcall(p.bar.SetValue, p.bar, i) end
                if p.halo then
                    p.halo:SetMinMaxValues(i - 1, i)
                    if not pcall(p.halo.SetValue, p.halo, v) then pcall(p.halo.SetValue, p.halo, i) end
                end
            end
        end
    end
    -- 허브 미리 보기용
    function ns.BuffRingNewWidget(style, parent) local w = NewWidget(style, parent); w:Show(); return w end
    function ns.BuffRingSetPips(w, stacks) SetPips(w, { stacks = stacks }, w.style) end
    local function Paint(e, w, c)
        local style = w.style
        SetPips(w, c, style)
        if w.icon then
            local ic = e.icon
            if not ic and e.ids and e.ids[1] and C_Spell and C_Spell.GetSpellTexture then ic = C_Spell.GetSpellTexture(e.ids[1]) end
            w.icon:SetTexture(ic or 134400)
        end
        if w.cd then
            local key = (c.exp or 0) .. ":" .. (c.dur or 0)
            if c.exp and c.dur and c.dur > 0 then
                if w.cdKey ~= key then w.cdKey = key; w.cd:SetCooldown(c.exp - c.dur, c.dur); w.cd:Show() end
            else w.cd:Hide(); w.cdKey = nil end
        end
        w.cur = c
    end

    ------------------------------------------------------------------
    -- 자리: ns.db.eclPoint = { x, y } · 크기 ns.db.eclScale · 고리 자리 = 고정 / 커서
    ------------------------------------------------------------------
    function ns.EclPoint()
        local p = ns.db and ns.db.eclPoint
        if p and tonumber(p[1]) and tonumber(p[2]) then return p[1], p[2] end
        local w, h = UIParent:GetWidth(), UIParent:GetHeight()
        return w / 2, h / 2 - 95
    end

    ------------------------------------------------------------------
    -- 돌리기
    ------------------------------------------------------------------
    local function Refresh()
        if ns.db and ns.db.buffPorOff then
            for _, w in pairs(widgets) do w:Hide(); Detach(w) end
            return
        end
        local list = Entries()
        local live = {}
        for _, e in ipairs(list) do live[e] = true end
        for e, w in pairs(widgets) do if not live[e] then w:Hide(); Detach(w); widgets[e] = nil end end
        local scan = ScanAll()
        for i, e in ipairs(list) do
            local w = WidgetFor(e)
            local c
            if test then
                local max = STYLES[w.style].max
                c = { stacks = math.max(1, (max > 0 and max or 1) - math.floor((GetTime() - test.t0) / 3)), exp = test.t0 + 15, dur = 15 }
                if GetTime() > test.t0 + 15 then test = nil; c = nil end
            else
                local ok, r = pcall(FindOne, e, scan)
                if ok then c = r else ns.cbLastErr = "Find: " .. tostring(r) end
            end
            if c then
                if c.proxy then Attach(w, c.proxy, e) else Detach(w) end
                Paint(e, w, c)
                if not w:IsShown() then w:Show() end
            else
                Detach(w); w:Hide(); w.cur = nil
            end
        end
    end
    ns.HudBuffPorRefresh = function() local ok, err = pcall(Refresh); if not ok then ns.cbLastErr = "Refresh: " .. tostring(err) end end

    -- 그리기 · 자리 맞추기 (보이는 것만 옆으로 나란히)
    local drv = CreateFrame("Frame", nil, UIParent)
    local tick = 0
    local function Drive(el)
        local t = GetTime()
        local vis = {}
        for _, e in ipairs(Entries()) do
            local w = widgets[e]
            if w and w:IsVisible() then vis[#vis + 1] = w end
        end
        local follow = ns.db and ns.db.buffPorMode == "cursor"
        local ax, ay
        if follow then
            local x, y = GetCursorPosition(); local us = UIParent:GetEffectiveScale()
            ax, ay = x / us, y / us
        else
            ax, ay = ns.EclPoint()
        end
        local userScale = ns.db and tonumber(ns.db.eclScale) or 1
        local gap = 92 * userScale
        local x0 = ax - (#vis - 1) * gap / 2
        local hideForLook = follow and IsMouselooking and IsMouselooking()
        for i, w in ipairs(vis) do
            if (w.pop or 0) > 0 then w.pop = math.max(0, w.pop - el) end
            local base = (w:GetParent() ~= UIParent) and UIParent:GetEffectiveScale() or 1
            w:SetScale(base * userScale * (1 + (w.pop or 0) * 1.6))
            local k = UIParent:GetEffectiveScale() / w:GetEffectiveScale()
            w:ClearAllPoints(); w:SetPoint("CENTER", UIParent, "BOTTOMLEFT", (x0 + (i - 1) * gap) * k, ay * k)
            local c = w.cur
            local fr
            if c and c.exp and c.dur and c.dur > 0 then fr = (c.exp - t) / c.dur end
            if w.Anim then w.Anim(w, fr, t) end
            if w.time then w.time:SetValue(math.max(0, math.min(1, fr or 1))) end
            local left = c and c.exp and (c.exp - t)
            local a = (left and left < 3 and left > -1) and (0.45 + 0.55 * math.abs(math.sin(t * 6))) or 1
            if hideForLook then a = 0 end
            w:SetAlpha(a)
        end
        tick = tick + el
        if tick >= 0.1 then tick = 0; ns.HudBuffPorRefresh() end
    end
    drv:SetScript("OnUpdate", function(_, el)
        local ok, err = pcall(Drive, el)
        if not ok then ns.cbLastErr = "Drive: " .. tostring(err); tick = 0 end
    end)
    ns.BuffRingDrive = Drive
    local bev = CreateFrame("Frame")
    bev:RegisterUnitEvent("UNIT_AURA", "player"); bev:RegisterEvent("PLAYER_ENTERING_WORLD"); bev:RegisterEvent("PLAYER_REGEN_ENABLED")
    bev:SetScript("OnEvent", function() ns.HudBuffPorRefresh() end)
    -- 전투 밖: 고른 버프의 /cdm 칸 번호표를 미리 외워 둬요 (전투 중엔 번호가 숨겨져서)
    C_Timer.NewTicker(2, function()
        if Locked() or InCombatLockdown() then return end
        for _, e in ipairs(Entries()) do pcall(ItemFor, e) end
    end)

    ------------------------------------------------------------------
    -- 이동 모드: 끌어서 옮기기 · 휠 = 크기
    ------------------------------------------------------------------
    local mv = CreateFrame("Frame", "LeelUI_EclMover", UIParent)
    mv:SetSize(96, 96); mv:SetFrameStrata("DIALOG"); mv:EnableMouse(true); mv:SetMovable(true)
    mv:RegisterForDrag("LeftButton"); mv:SetClampedToScreen(true)
    local function PlaceMover() local x, y = ns.EclPoint(); mv:ClearAllPoints(); mv:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y) end
    -- 다른 이동 창처럼: 끄는 동안 격자(8)에 딱딱 붙어요
    local SNAP = 8
    local function Snap(v) return (ns.db and ns.db.grid) and (math.floor(v / SNAP + 0.5) * SNAP) or math.floor(v + 0.5) end
    local dragDX, dragDY
    mv:SetScript("OnDragStart", function()
        if InCombatLockdown() then return end
        local cx, cy = GetCursorPosition(); local s = UIParent:GetEffectiveScale()
        local x, y = mv:GetCenter()
        dragDX, dragDY = cx / s - x, cy / s - y
        mv:SetScript("OnUpdate", function()
            local px, py = GetCursorPosition(); local sc = UIParent:GetEffectiveScale()
            local nx, ny = Snap(px / sc - dragDX), Snap(py / sc - dragDY)
            mv:ClearAllPoints(); mv:SetPoint("CENTER", UIParent, "BOTTOMLEFT", nx, ny)
            if ns.db then ns.db.eclPoint = { nx, ny } end
        end)
    end)
    mv:SetScript("OnDragStop", function()
        mv:SetScript("OnUpdate", nil)
        local x, y = mv:GetCenter()
        if ns.db and x then ns.db.eclPoint = { Snap(x), Snap(y) } end
        PlaceMover()
    end)
    -- 방향키 미세 이동 (Shift = 10)
    mv:EnableKeyboard(false)
    mv:SetScript("OnEnter", function(self) self:EnableKeyboard(true) end)
    mv:SetScript("OnLeave", function(self) self:EnableKeyboard(false) end)
    mv:SetScript("OnKeyDown", function(self, key)
        local d = IsShiftKeyDown() and 10 or 1
        local m = ({ LEFT = { -d, 0 }, RIGHT = { d, 0 }, UP = { 0, d }, DOWN = { 0, -d } })[key]
        if m and ns.db then
            self:SetPropagateKeyboardInput(false)
            local x, y = ns.EclPoint(); ns.db.eclPoint = { x + m[1], y + m[2] }; PlaceMover()
        else self:SetPropagateKeyboardInput(true) end
    end)
    mv:EnableMouseWheel(true)
    mv:SetScript("OnMouseWheel", function(_, d)
        if not ns.db then return end
        local v = (tonumber(ns.db.eclScale) or 1) + d * 0.1
        ns.db.eclScale = math.max(0.6, math.min(2, math.floor(v * 10 + 0.5) / 10))
        if ns.Print then ns.Print((L("버프 고리 크기 %d%%")):format(ns.db.eclScale * 100)) end
    end)
    mv:Hide()
    ns.EclMover = mv
    C_Timer.After(0, function() if ns.MoveSkin then pcall(ns.MoveSkin, mv, L("버프 고리")) end end)
    if ns.SetMoveMode then
        hooksecurefunc(ns, "SetMoveMode", function()
            local on = ns.moving and not (ns.db and ns.db.buffPorMode == "cursor")
            if on then PlaceMover(); mv:Show(); if SlashCmdList.LEELBUFFPOR then SlashCmdList.LEELBUFFPOR() end
            else mv:Hide() end
        end)
    end

    ------------------------------------------------------------------
    -- /cdm 도우미: 추적 중인 강화 효과에 넣기 · 편집 모드 확인
    ------------------------------------------------------------------
    -- 내 직업 버프 전체 (/cdm이 아는 버프 · 공격해야 켜지는 것도)
    function ns.BuffRingClassBuffs()
        local out, seen = {}, {}
        if not (C_CooldownViewer and C_CooldownViewer.GetCooldownViewerCategorySet) then return out end
        for _, cat in ipairs({ 2, 3 }) do   -- 2 = 추적 강화 효과, 3 = 추적 막대
            local ok, ids = pcall(C_CooldownViewer.GetCooldownViewerCategorySet, cat, true)
            if ok and type(ids) == "table" then
                for _, cid in ipairs(ids) do
                    if not seen[cid] then
                        seen[cid] = true
                        local ok2, info = pcall(C_CooldownViewer.GetCooldownViewerCooldownInfo, cid)
                        if ok2 and type(info) == "table" then
                            local sid = info.overrideTooltipSpellID or info.overrideSpellID or info.spellID
                            local name = sid and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(sid)
                            local icon = sid and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(sid)
                            if name and not ns.IsSecret(name) then
                                local ids2 = {}
                                for _, x in ipairs({ info.spellID, info.overrideSpellID, info.overrideTooltipSpellID }) do if x then ids2[#ids2 + 1] = x end end
                                if type(info.linkedSpellIDs) == "table" then for _, l in ipairs(info.linkedSpellIDs) do ids2[#ids2 + 1] = l end end
                                out[#out + 1] = { cid = cid, name = name, icon = icon, ids = ids2 }
                            end
                        end
                    end
                end
            end
        end
        return out
    end
    -- /cdm "추적 중인 강화 효과"에 넣기 (바뀐 건 다시 불러오기 후 깨끗하게 적용돼요)
    function ns.BuffRingAddToCDM(cid)
        if not cid or InCombatLockdown() then return false end
        local s = _G.CooldownViewerSettings
        if not (s and s.GetDataProvider) then return false end
        local ok = pcall(function()
            local dp = s:GetDataProvider()
            dp:SetCooldownToCategory(cid, (Enum.CooldownViewerCategory and Enum.CooldownViewerCategory.TrackedBuff) or 2)
            if s.SaveCurrentLayout then s:SaveCurrentLayout() end
        end)
        if ok and ns.db then ns.db.buffRingNeedReload = true end
        return ok
    end
    -- 편집 모드 설정이 전투 중에 보이게 돼 있는지 (항상/전투 중 표시 + 비활성 숨기기)
    function ns.BuffRingViewerOK()
        local v = _G.BuffIconCooldownViewer
        if not v then return false, "no" end
        local okV, vis = pcall(function() return v.visibleSetting end)
        local okH, hide = pcall(function() return v.hideWhenInactive end)
        local E = Enum.CooldownViewerVisibleSetting
        if okV and E and vis == E.Hidden then return false, "hidden" end
        if okH and hide ~= true then return false, "inactive" end
        return true
    end
    function ns.BuffRingFixEditMode()
        if InCombatLockdown() then ns.Print(L("전투가 끝나면 할 수 있어요.")) return end
        local em = _G.EditModeManagerFrame
        if em then
            pcall(ShowUIPanel, em)
            C_Timer.After(0.3, function()
                if _G.BuffIconCooldownViewer and em.SelectSystem then pcall(em.SelectSystem, em, _G.BuffIconCooldownViewer) end
            end)
        end
        ns.Print(L("편집 모드 > 추적 중인 강화 효과: 가시성 = 항상 표시 · 비활성 상태일 때 숨기기 체크"))
    end

    ------------------------------------------------------------------
    -- 고르기 창: /르엘버프
    ------------------------------------------------------------------
    local pick
    local function Toggle(cand)
        local list = Entries()
        for i, e in ipairs(list) do
            if (cand.cid and e.cid == cand.cid) or e.name == cand.name then
                table.remove(list, i)
                local w = widgets[e]; if w then w:Hide(); Detach(w); widgets[e] = nil end
                return
            end
        end
        if #list >= 4 then ns.Print(L("버프 고리는 4개까지예요. 하나를 빼고 넣어 주세요.")) return end
        local e = { name = cand.name, ids = {}, style = GuessStyle(cand.name), cid = cand.cid, icon = cand.icon }
        for _, id in ipairs(cand.ids or {}) do AddId(e, id) end
        if e.style == "eclipse" then AddId(e, 408255) end
        list[#list + 1] = e
        if cand.cid and not TrackedCids()[cand.cid] then ns.BuffRingAddToCDM(cand.cid) end
    end
    local function Selected(cand)
        for _, e in ipairs(Entries()) do
            if (cand.cid and e.cid == cand.cid) or e.name == cand.name then return e end
        end
    end
    -- C안: 직업 추천 카드 2×2 + 아래 "다른 버프" 접힌 줄
    local REC = {
        DRUID   = { "일월식", "청명의 전조", "자연의 은혜", "자연의 신속함" },
        WARRIOR = { "질풍", "격노", "피의 전율", "휩쓸기 일격" },
        MAGE    = { "열기", "비전 작렬", "미사일 쇄도", "서리의 손가락" },
        ROGUE   = { "독 강화", "폭풍의 칼날", "아드레날린 촉진", "냉혈" },
        HUNTER  = { "광란", "치명적인 상", "먹잇감 노출", "신속한 사냥" },
        PALADIN = { "복수", "봉인 분노", "응징", "신성한 방패" },
        PRIEST  = { "마력 주입", "내면의 집중", "암흑의 영감", "순교" },
        SHAMAN  = { "소용돌이치는 무기", "선견자의 분노", "번개 숙련", "물의 보호막" },
        WARLOCK = { "황혼", "학살", "그림자와 불꽃", "악마의 희생" },
    }
    local CLASS_KO = { DRUID = "드루이드", WARRIOR = "전사", MAGE = "마법사", ROGUE = "도적", HUNTER = "사냥꾼",
                       PALADIN = "성기사", PRIEST = "사제", SHAMAN = "주술사", WARLOCK = "흑마법사" }
    local PINK, INK = { 0.949, 0.702, 0.761 }, { 0.1, 0.04, 0.05 }
    local PLATE, PLATE2 = { 0.145, 0.11, 0.1 }, { 0.18, 0.137, 0.133 }
    local function Desc(cand)
        local GD = C_Spell and C_Spell.GetSpellDescription
        for _, id in ipairs(cand.ids or {}) do
            local ok, d = pcall(GD or function() end, id)
            if ok and type(d) == "string" and d ~= "" and not ns.IsSecret(d) then
                d = d:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n.*", "")
                if #d > 0 then return d end
            end
        end
        return ""
    end
    -- 카드 4장: 고른 것 먼저 → 직업 추천 → 나머지 순
    local function CardList(all)
        local out, used = {}, {}
        local function key(c) return c.cid or c.name end
        for _, e in ipairs(Entries()) do
            local c
            for _, x in ipairs(all) do if (e.cid and x.cid == e.cid) or x.name == e.name then c = x break end end
            c = c or { name = e.name, cid = e.cid, icon = e.icon, ids = e.ids }
            out[#out + 1] = c; used[key(c)] = true
            if #out >= 4 then return out end
        end
        local cls = select(2, UnitClass("player"))
        for _, nm in ipairs(REC[cls] or {}) do
            for _, x in ipairs(all) do
                if not used[key(x)] and x.name and x.name:find(nm, 1, true) then out[#out + 1] = x; used[key(x)] = true; break end
            end
            if #out >= 4 then return out end
        end
        for _, x in ipairs(all) do
            if #out >= 4 then break end
            if not used[key(x)] and GuessStyle(x.name) ~= "timer" then out[#out + 1] = x; used[key(x)] = true end
        end
        for _, x in ipairs(all) do
            if #out >= 4 then break end
            if not used[key(x)] then out[#out + 1] = x; used[key(x)] = true end
        end
        return out, used
    end
    local function Switch(parent)
        local b = CreateFrame("Button", nil, parent); b:SetSize(36, 20)
        b.bg = ns.RoundRect(b, 10, PLATE2, "ARTWORK", 0, 0)
        b.knob = b:CreateTexture(nil, "OVERLAY"); b.knob:SetTexture(M .. "circle"); b.knob:SetSize(14, 14)
        function b:Set(on)
            self.bg:SetColor(on and PINK or { 0.3, 0.24, 0.23 }, 1)
            self.knob:ClearAllPoints(); self.knob:SetPoint(on and "RIGHT" or "LEFT", on and -3 or 3, 0)
            self.knob:SetVertexColor(on and INK[1] or 0.55, on and INK[2] or 0.48, on and INK[3] or 0.47, 1)
        end
        return b
    end
    local function Chip(parent)
        local b = CreateFrame("Button", nil, parent); b:SetHeight(20)
        b.bg = ns.RoundRect(b, 10, PLATE2, "ARTWORK", 0, 0)
        b.fs = ns.Font(b, 11); b.fs:SetPoint("CENTER")
        function b:SetLabel(t) self.fs:SetText(t); self:SetWidth(self.fs:GetStringWidth() + 20) end
        b:SetScript("OnEnter", function(self) self.bg:SetColor({ 0.27, 0.2, 0.19 }, 1) end)
        b:SetScript("OnLeave", function(self) self.bg:SetColor(PLATE2, 1) end)
        return b
    end
    local function Card(f, i)
        local c = f.cards[i]
        if c then return c end
        c = CreateFrame("Frame", nil, f); c:SetSize(354, 118)
        c.edge = ns.RoundRect(c, 14, PINK, "BACKGROUND", 0, 0)
        c.fill = ns.RoundRect(c, 13, PLATE, "BACKGROUND", 1, 2)
        c.ic = c:CreateTexture(nil, "ARTWORK"); c.ic:SetSize(34, 34); c.ic:SetPoint("TOPLEFT", 14, -14); c.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        c.name = ns.Font(c, 14); c.name:SetPoint("TOPLEFT", c.ic, "TOPRIGHT", 10, -1); c.name:SetWidth(220); c.name:SetJustifyH("LEFT")
        c.desc = ns.Font(c, 10.5, { 0.73, 0.63, 0.62 }); c.desc:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -3); c.desc:SetWidth(232)
        c.desc:SetJustifyH("LEFT"); c.desc:SetHeight(26); if c.desc.SetMaxLines then c.desc:SetMaxLines(2) end
        c.sw = Switch(c); c.sw:SetPoint("TOPRIGHT", -14, -16)
        c.chip = Chip(c); c.chip:SetPoint("BOTTOMLEFT", 14, 12)
        c.stage = CreateFrame("Frame", nil, c); c.stage:SetSize(90, 70); c.stage:SetPoint("BOTTOMRIGHT", -8, 4)
        c.ws = {}
        c:SetScript("OnUpdate", function(self)
            local w = self.cur
            if not w then return end
            local t = GetTime() % 8
            local S = STYLES[w.style]
            if S and S.max > 0 then
                local n = math.min(S.max, 1 + math.floor(t / 0.8))
                if t > 0.8 * S.max + 1.5 then n = math.max(1, S.max - math.floor((t - 0.8 * S.max - 1.5) / 0.9)) end
                SetPips(w, { stacks = n }, w.style)
            end
            local fr = math.max(0, 1 - t / 7.5)
            if w.Anim then pcall(w.Anim, w, fr, GetTime()) end
            if w.time then w.time:SetValue(fr) end
            if w.cd and (not w.pvT or t < w.pvT) then w.cd:SetCooldown(GetTime() - t, 7.5) end
            w.pvT = t
        end)
        f.cards[i] = c
        return c
    end
    local function SmallIcon(f, i)
        local b = f.smalls[i]
        if b then return b end
        b = CreateFrame("Button", nil, f.more); b:SetSize(32, 32)
        b.edge = b:CreateTexture(nil, "BACKGROUND"); b.edge:SetPoint("TOPLEFT", -2, 2); b.edge:SetPoint("BOTTOMRIGHT", 2, -2)
        b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetAllPoints(); b.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.lab = ns.Font(b, 9.5, { 0.8, 0.7, 0.72 }); b.lab:SetPoint("TOP", b, "BOTTOM", 0, -3); b.lab:SetWidth(52); b.lab:SetHeight(12)
        b.lab:SetWordWrap(false)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(self.cand.name, 1, 1, 1)
            local d = Desc(self.cand); if d ~= "" then GameTooltip:AddLine(d, 0.8, 0.75, 0.74, true) end
            GameTooltip:AddLine(L("누르면 위 카드로 들어가요"), 0.95, 0.7, 0.76); GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:SetScript("OnClick", function(self) Toggle(self.cand); ns.HudBuffPorRefresh(); pick:Refresh() end)
        f.smalls[i] = b
        return b
    end
    local function BuildPick()
        local f = CreateFrame("Frame", "LeelUI_BuffPick", UIParent)
        f:SetSize(760, 470); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
        f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
        f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
        ns.RoundPlate(f, 18, { 0.11, 0.082, 0.075, 0.97 }, { 0.949, 0.702, 0.761, 0.35 })
        tinsert(UISpecialFrames, "LeelUI_BuffPick")
        f.title = ns.Font(f, 17); f.title:SetPoint("TOPLEFT", 20, -18); f.title:SetText(L("버프 고리"))
        f.sub = ns.Font(f, 11.5, { 0.73, 0.63, 0.62 }); f.sub:SetPoint("LEFT", f.title, "RIGHT", 10, -1)
        local close = CreateFrame("Button", nil, f); close:SetSize(26, 26); close:SetPoint("TOPRIGHT", -14, -14)
        local cbg = close:CreateTexture(nil, "ARTWORK"); cbg:SetTexture(M .. "circle"); cbg:SetAllPoints(); cbg:SetVertexColor(0.18, 0.137, 0.133, 1)
        local cx = close:CreateTexture(nil, "OVERLAY"); cx:SetTexture(M .. "hb_x"); cx:SetSize(13, 13); cx:SetPoint("CENTER")
        close:SetScript("OnClick", function() f:Hide() end)
        f.cards, f.smalls = {}, {}
        -- 다른 버프
        f.moreTitle = ns.Font(f, 13); f.moreT = f.moreTitle
        f.moreBtn = CreateFrame("Button", nil, f); f.moreBtn:SetSize(70, 18)
        f.moreBtn.fs = ns.Font(f.moreBtn, 11, { 0.73, 0.63, 0.62 }); f.moreBtn.fs:SetPoint("LEFT")
        f.moreBtn:SetScript("OnClick", function() f.expanded = not f.expanded; f:Refresh() end)
        local box = CreateFrame("EditBox", nil, f); box:SetSize(200, 24); box:SetAutoFocus(false); box:SetFont(ns.FONT, 12, "")
        box:SetTextInsets(26, 10, 0, 0); box.bg = ns.RoundRect(box, 12, PLATE2, "BACKGROUND", 0, 0)
        local mag = box:CreateTexture(nil, "ARTWORK"); mag:SetTexture(M .. "hb_search"); mag:SetSize(12, 12); mag:SetPoint("LEFT", 9, 0); mag:SetVertexColor(PINK[1], PINK[2], PINK[3])
        box.ph = box:CreateFontString(nil, "ARTWORK"); box.ph:SetFont(ns.FONT, 12, ""); box.ph:SetTextColor(0.62, 0.54, 0.52); box.ph:SetPoint("LEFT", 26, 0)
        box.ph:SetText(L("이름으로 찾아 넣기"))
        box:SetScript("OnTextChanged", function(self) self.ph:SetShown((self:GetText() or "") == ""); f.query = (self:GetText() or ""):lower(); if f.query ~= "" then f.expanded = true end; f:Refresh() end)
        box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
        box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        f.box = box
        f.more = CreateFrame("Frame", nil, f)
        -- 아래
        f.status = ns.Font(f, 12); f.status:SetPoint("BOTTOMLEFT", 20, 18); f.status:SetJustifyH("LEFT")
        f.view = ns.MakeButton(f, L("게임에서 보기"), false, function() if SlashCmdList.LEELBUFFPOR then SlashCmdList.LEELBUFFPOR() end end, 110)
        f.view:SetHeight(26); f.view:SetPoint("BOTTOMRIGHT", -16, 12)
        f.fix = ns.MakeButton(f, L("고치기"), true, function() ns.BuffRingFixEditMode() end, 70); f.fix:SetHeight(26); f.fix:SetPoint("RIGHT", f.view, "LEFT", -6, 0)
        f.reload = ns.MakeButton(f, L("다시 불러오기"), true, function() ReloadUI() end, 100); f.reload:SetHeight(26); f.reload:SetPoint("RIGHT", f.view, "LEFT", -6, 0)
        f:SetScript("OnShow", function() f:Refresh() end)
        return f
    end
    local function PickRefresh(f)
        local cls = select(2, UnitClass("player"))
        f.sub:SetText(L(CLASS_KO[cls] or "") .. " · " .. L("켜고 싶은 버프를 골라요 · 4개까지"))
        local all = ns.BuffRingClassBuffs()
        -- 지금 걸린 짧은 버프도 (목록에 없는 것만)
        local scan = ScanAll()
        if scan then
            local have = {}; for _, x in ipairs(all) do have[x.name] = true end
            for _, a in ipairs(scan) do
                local n, d = Clean(a.name), Clean(a.duration)
                if n and not have[n] and d and d > 0 and d < 600 then have[n] = true; all[#all + 1] = { name = n, icon = Clean(a.icon), ids = { Clean(a.spellId) } } end
            end
        end
        local cards = CardList(all)
        local tracked = TrackedCids()
        local onN = 0
        for i = 1, 4 do
            local c = Card(f, i)
            local cand = cards[i]
            if cand then
                local e = Selected(cand)
                local on = e ~= nil
                if on then onN = onN + 1 end
                c:ClearAllPoints(); c:SetPoint("TOPLEFT", f, "TOPLEFT", 20 + ((i - 1) % 2) * 366, -52 - math.floor((i - 1) / 2) * 128)
                c.edge:SetColor(on and PINK or PLATE, 1)
                c.fill:SetColor(on and PLATE2 or PLATE, 1)
                c.ic:SetTexture(cand.icon or 134400)
                c.name:SetText(cand.name or "?")
                c.desc:SetText(Desc(cand))
                c.sw:Set(on)
                c.sw:SetScript("OnClick", function() Toggle(cand); ns.HudBuffPorRefresh(); f:Refresh() end)
                local style = (e and e.style) or GuessStyle(cand.name)
                c.chip:SetLabel(L(STYLES[style].label) .. " |TInterface\\Buttons\\Arrow-Down-Up:11:11:0:-3|t")
                c.chip:SetScript("OnClick", function()
                    local ee = Selected(cand)
                    if not ee then Toggle(cand); ee = Selected(cand) end
                    if not ee then return end
                    local k = 1; for j, sn in ipairs(ORDER) do if sn == ee.style then k = j end end
                    ee.style = ORDER[k % #ORDER + 1]; ee.userStyle = true
                    ns.HudBuffPorRefresh(); f:Refresh()
                end)
                -- 모양 미리 보기
                for _, w in pairs(c.ws) do w:Hide() end
                local w = c.ws[style]
                if not w then w = ns.BuffRingNewWidget(style, c.stage); w:ClearAllPoints(); w:SetPoint("CENTER"); w:SetScale(0.82); c.ws[style] = w end
                if w.icon then w.icon:SetTexture(cand.icon or 134400) end
                w:Show(); w:SetAlpha(on and 1 or 0.55); c.cur = w
                c:Show()
            else
                c:Hide()
            end
        end
        -- 다른 버프
        local rest = {}
        local inCards = {}; for _, x in ipairs(cards) do inCards[x.cid or x.name] = true end
        for _, x in ipairs(all) do
            if not inCards[x.cid or x.name] and (not f.query or f.query == "" or (x.name or ""):lower():find(f.query, 1, true)) then rest[#rest + 1] = x end
        end
        local y0 = -52 - 2 * 128 - 6
        f.moreTitle:ClearAllPoints(); f.moreTitle:SetPoint("TOPLEFT", f, "TOPLEFT", 22, y0)
        f.moreTitle:SetText((L("다른 버프 %d개")):format(#rest))
        f.moreBtn:ClearAllPoints(); f.moreBtn:SetPoint("LEFT", f.moreTitle, "RIGHT", 10, 0)
        f.moreBtn.fs:SetText(f.expanded and (L("접기") .. " |TInterface\\Buttons\\Arrow-Up-Up:11:11:0:3|t") or (L("펼치기") .. " |TInterface\\Buttons\\Arrow-Down-Up:11:11:0:-3|t"))
        f.box:ClearAllPoints(); f.box:SetPoint("TOPRIGHT", f, "TOPRIGHT", -20, y0 + 5)
        f.more:ClearAllPoints(); f.more:SetPoint("TOPLEFT", f, "TOPLEFT", 22, y0 - 24); f.more:SetSize(716, 10)
        local perRow = f.expanded and 12 or 16
        local rows = f.expanded and math.max(1, math.ceil(#rest / perRow)) or 1
        local shown = 0
        for i, x in ipairs(rest) do
            if i > perRow * rows then break end
            local b = SmallIcon(f, i)
            b.cand = x
            b.ic:SetTexture(x.icon or 134400)
            local sel = Selected(x) ~= nil
            b.edge:SetColorTexture(sel and PINK[1] or 0.08, sel and PINK[2] or 0.06, sel and PINK[3] or 0.05, 1)
            b.lab:SetText(x.name or ""); b.lab:SetShown(f.expanded and true or false)
            local col, row = (i - 1) % perRow, math.floor((i - 1) / perRow)
            local gx = f.expanded and 59 or 44.5
            local gy = f.expanded and 54 or 40
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", f.more, "TOPLEFT", col * gx, -row * gy)
            b:SetAlpha(f.expanded and 1 or 0.8)
            b:Show(); shown = i
        end
        for i = shown + 1, #f.smalls do f.smalls[i]:Hide() end
        local extra = f.expanded and (rows * 54 - 40) or 0
        f:SetHeight(470 + math.max(0, extra))
        -- 상태 줄
        local okV = ns.BuffRingViewerOK()
        local needReload = ns.db and ns.db.buffRingNeedReload
        local CHK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t "
        if needReload then
            f.status:SetText("|cffffd38a" .. L("/cdm에 넣었어요 · [다시 불러오기]를 한 번 눌러 주세요") .. "|r")
        elseif not okV then
            f.status:SetText("|cffffd38a" .. L("전투 중에도 보려면 [고치기] 한 번") .. "|r")
        elseif onN > 0 or #Entries() > 0 then
            f.status:SetText("|cff9fe0b4" .. CHK .. (L("%d개 켜짐 · 전투 중에도 보여요")):format(#Entries()) .. "|r")
        else
            f.status:SetText("|cffb9a19f" .. L("카드의 스위치를 켜 보세요") .. "|r")
        end
        f.reload:SetShown(needReload and true or false)
        f.fix:SetShown(not okV and not needReload)
    end
    function ns.BuffRingPick()
        if not pick then pick = BuildPick(); pick.Refresh = PickRefresh end
        if pick:IsShown() then pick:Hide() else pick:Show() end
    end
    -- 다시 불러오면 "넣는 중" 표시 지우기
    local rl = CreateFrame("Frame"); rl:RegisterEvent("PLAYER_LOGIN")
    rl:SetScript("OnEvent", function() if ns.db then ns.db.buffRingNeedReload = nil end end)
    SLASH_LEELBUFFRING1 = "/르엘버프"; SLASH_LEELBUFFRING2 = "/leelbuff"
    SlashCmdList.LEELBUFFRING = function() ns.BuffRingPick() end

    ------------------------------------------------------------------
    -- 미리 보기 · 점검
    ------------------------------------------------------------------
    SLASH_LEELBUFFPOR1 = "/르엘버프시험"; SLASH_LEELBUFFPOR2 = "/leelbuffpor"
    SlashCmdList.LEELBUFFPOR = function()
        if #Entries() == 0 then
            local list = Entries(); list[1] = { name = "일월식", ids = { 408255 }, style = "eclipse" }
        end
        test = { t0 = GetTime() }
        for _, w in pairs(widgets) do w:Hide() end
        ns.HudBuffPorRefresh()
    end
    SLASH_LEELBUFFLIST1 = "/르엘버프목록"; SLASH_LEELBUFFLIST2 = "/leelbufflist"
    SlashCmdList.LEELBUFFLIST = function()
        local P = function(m) print("|cfff2b3c2[르엘 버프]|r " .. m) end
        P("끔=" .. tostring(ns.db and ns.db.buffPorOff and true or false) .. " · 잠김=" .. tostring(Locked() and true or false))
        local okV, why = ns.BuffRingViewerOK()
        P("/cdm 편집 모드 설정: " .. (okV and "좋아요" or ("고쳐야 해요 (" .. tostring(why) .. ")")))
        local tracked = TrackedCids()
        for i, e in ipairs(Entries()) do
            local w = widgets[e]
            local c = w and w.cur
            P(("%d. %s · 모양 %s · 번호 %s · 번호표 %s%s · 보임 %s · 붙음 %s · 중첩 %s"):format(i, tostring(e.name), tostring(e.style),
                table.concat(e.ids or {}, ","), tostring(e.cid), (e.cid and tracked[e.cid]) and "(/cdm 있음)" or "",
                tostring(w and w:IsVisible()), tostring(w and w:GetParent() ~= UIParent),
                c and (c.sapps ~= nil and "(숨김)" or tostring(c.stacks)) or "-"))
        end
        if ns.cbLastErr then P("마지막 오류: " .. ns.cbLastErr) end
    end
end

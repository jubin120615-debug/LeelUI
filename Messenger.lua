-- LeelUI / Messenger.lua
-- 르엘 귓말 메신저 (A안 보강): 카톡처럼 왼쪽 = 대화한 사람 · 오른쪽 = 말풍선
--   * 사람 목록: 검색 · 전체/친구/길드/배틀넷 탭 · 고정 · 접속 점 · 안 읽은 수
--   * 대화: 머리 줄(레벨 · 직업 · 지역 · 초대 · 친구 · 고정) · 날짜 줄 · 템 링크(마우스 = 툴팁) · 파티 초대 알림
--   * 빠른 답장 · 입력칸 (Enter 보내기 · Shift+클릭 템 = 링크 · ↑↓ = 최근 보낸 말)
--   * 채팅창 위 얼굴 줄: 귓말 오면 하트 박동 · 안 읽음 고리 · 마우스 = 정보 · 클릭 = 메신저 · 오른쪽 클릭 = 줄에서 빼기
--   * 설정: 귓말은 메신저에만 · 소리 · 전투 중 조용히 · 기록 남기기 · 바쁨 자동 답장
--   /귓말 = 열기

local _, ns = ...
local C = ns.C
local function L(s) return ns.L and ns.L(s) or s end
local PK, DIM, GREEN, BN = C.acc, { 0.66, 0.57, 0.56 }, { 0.50, 0.88, 0.63 }, { 0.50, 0.72, 1.00 }
local MAXLINES = 50

local function DB()
    ns.db.msgr = ns.db.msgr or {}
    local d = ns.db.msgr
    if d.on == nil then d.on = true end
    if d.only == nil then d.only = false end
    if d.sound == nil then d.sound = true end
    if d.quiet == nil then d.quiet = true end
    if d.log == nil then d.log = true end
    if d.busy == nil then d.busy = false end
    d.busyText = d.busyText or "지금 바빠요. 조금 뒤에 답할게요!"
    d.quick = d.quick or { "ㅇㅋ", "잠시만요", "감사합니다!", "지금 사냥 중이에요" }
    d.convs = d.convs or {}
    d.pins = d.pins or {}
    return d
end
ns.MsgrDB = DB
local function On() return ns.db and DB().on ~= false end
local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Short(n) if type(n) ~= "string" or Secret(n) then return n end return (n:gsub("%-.*$", "")) end
local function First(s)
    if type(s) ~= "string" or Secret(s) or s == "" then return "?" end
    return s:match("^[%z\1-\127\194-\244][\128-\191]*") or "?"
end
local function ClassCol(cls)
    local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
    if c then return { c.r, c.g, c.b } end
    return { 0.55, 0.47, 0.48 }
end
local function Now() return time() end

----------------------------------------------------------------------
-- 사람 정보: 친구 · 길드에서 접속 · 레벨 · 지역 (없으면 모름)
----------------------------------------------------------------------
local CLASS_OF = {}
do
    for k, v in pairs(LOCALIZED_CLASS_NAMES_MALE or {}) do CLASS_OF[v] = k end
    for k, v in pairs(LOCALIZED_CLASS_NAMES_FEMALE or {}) do CLASS_OF[v] = k end
end
local guildCache, guildAt = {}, -100
local function Guild()
    if GetTime() - guildAt < 10 then return guildCache end
    guildAt = GetTime(); wipe(guildCache)
    if IsInGuild and IsInGuild() and GetNumGuildMembers then
        for i = 1, (GetNumGuildMembers() or 0) do
            local ok, name, _, _, lv, _, zone, _, _, online, _, cls = pcall(GetGuildRosterInfo, i)
            if ok and type(name) == "string" and not Secret(name) then
                guildCache[Short(name)] = { online = online, lv = lv, zone = zone, cls = cls, guild = true }
            end
        end
    end
    return guildCache
end
local function Info(cv)
    if cv.bn then
        local info = { bn = true }
        if C_BattleNet and C_BattleNet.GetAccountInfoByID then
            local ok, a = pcall(C_BattleNet.GetAccountInfoByID, cv.bn)
            if ok and a then
                info.online = a.gameAccountInfo and a.gameAccountInfo.isOnline
                local g = a.gameAccountInfo
                if g and g.characterName and not Secret(g.characterName) then
                    info.char = g.characterName; info.lv = g.characterLevel; info.zone = g.areaName
                    info.cls = g.className and CLASS_OF[g.className]
                end
            end
        end
        return info
    end
    local s = Short(cv.name)
    local g = Guild()[s]
    if g then return g end
    if C_FriendList and C_FriendList.GetFriendInfo then
        local ok, f = pcall(C_FriendList.GetFriendInfo, s)
        if ok and type(f) == "table" then
            return { online = f.connected, lv = f.level, zone = f.area, cls = f.className and CLASS_OF[f.className], friend = true }
        end
    end
    return {}
end

----------------------------------------------------------------------
-- 대화 저장
----------------------------------------------------------------------
local F, Paint, Toast, PaintPill
local sel   -- 지금 보는 대화 키
local function Conv(key, name, bn)
    local d = DB()
    local cv = d.convs[key]
    if not cv then
        cv = { name = name, bn = bn, lines = {}, unread = 0, t = Now() }
        d.convs[key] = cv
    end
    if name and not Secret(name) then cv.name = name end
    return cv
end
local function Add(key, line)
    local cv = DB().convs[key]
    if not cv then return end
    line.t = line.t or Now()
    cv.lines[#cv.lines + 1] = line
    while #cv.lines > MAXLINES do table.remove(cv.lines, 1) end
    cv.t = line.t
end
local function Visible() return F and F:IsShown() end

-- 와우 포에버는 보낸 사람을 "성기사 기애란"(직업 + 이름)으로 줄 때가 있어요 → 앞의 직업 이름만 떼요
--   (포에버는 "창크 재력단"처럼 이름에 띄어쓰기가 있을 수 있어서, 직업이 아니면 그대로 둬요)
local function CleanName(name)
    if type(name) ~= "string" or Secret(name) or not name:find(" ", 1, true) then return name, nil end
    local first, rest = name:match("^(%S+)%s+(.+)$")
    if first and CLASS_OF[first] and rest then return rest, CLASS_OF[first] end
    return name, nil
end
local function KeyOfName(name)
    if type(name) ~= "string" or Secret(name) then return nil end
    name = CleanName(name)
    if not name:find("-", 1, true) then
        local realm = GetNormalizedRealmName and GetNormalizedRealmName()
        if realm and realm ~= "" then
            -- 같은 서버 사람은 "이름" 그대로 오기도 해서, 저장된 키가 있으면 그걸로
            for k, cv in pairs(DB().convs) do if not cv.bn and Short(k) == name then return k end end
        end
    end
    return name
end

local busyAt = {}
local function OnWhisper(event, text, sender, ...)
    if not On() then return end
    local bnID = select(11, ...)
    local guid = select(10, ...)
    local me = event == "CHAT_MSG_WHISPER_INFORM" or event == "CHAT_MSG_BN_WHISPER_INFORM"
    local isBN = event == "CHAT_MSG_BN_WHISPER" or event == "CHAT_MSG_BN_WHISPER_INFORM"
    local key, cv
    if isBN then
        if type(bnID) ~= "number" or Secret(bnID) then return end
        key = "bn:" .. bnID
        cv = Conv(key, (not Secret(sender)) and sender or nil, bnID)
    else
        -- 이름은 GUID 가 주는 진짜 이름 · 서버가 제일 정확해요 (없으면 보낸 사람 글자에서)
        local gName, gRealm, gCls
        if type(guid) == "string" and not Secret(guid) and GetPlayerInfoByGUID then
            local ok, _, cls, _, _, _, nm, realm = pcall(GetPlayerInfoByGUID, guid)
            if ok then gCls = cls; if type(nm) == "string" and nm ~= "" and not Secret(nm) then gName, gRealm = nm, realm end end
        end
        if gName then key = (gRealm and gRealm ~= "" and not Secret(gRealm)) and (gName .. "-" .. gRealm) or KeyOfName(gName)
        else key = KeyOfName(sender) end
        if not key then return end
        cv = Conv(key, key)
        local _, wc = CleanName(sender)
        cv.cls = gCls or wc or cv.cls
    end
    local x = text
    if Secret(x) then x = L("(전투 중 받은 말이라 여기선 못 읽어요 · 채팅창에서 봐 주세요)") end
    Add(key, { me = me, x = x })
    if not me then
        if not (Visible() and sel == key) then cv.unread = (cv.unread or 0) + 1 end
        local fight = InCombatLockdown()
        if DB().sound and not (DB().quiet and fight) then
            local cd = ns.ChatDB and ns.ChatDB()
            if not (cd and cd.wSound) then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081, "Master") end
        end
        if Toast and not (Visible() and sel == key) then Toast(key) end
        -- 바쁨 자동 답장 (사람마다 5분에 한 번)
        if DB().busy and not isBN and (not busyAt[key] or Now() - busyAt[key] > 300) then
            busyAt[key] = Now()
            pcall(SendChatMessage, DB().busyText, "WHISPER", nil, key)
        end
    end
    if Visible() then Paint() end
    if PaintPill then PaintPill() end
end

----------------------------------------------------------------------
-- 보내기
----------------------------------------------------------------------
local hist, histAt = {}, 0
local function Send(text)
    local cv = sel and DB().convs[sel]
    if not cv or type(text) ~= "string" then return end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return end
    if cv.test then
        Add(sel, { me = true, x = text }); if Paint then Paint() end; return   -- 시험 상대: 실제로 안 보내요
    end
    if cv.bn then
        if BNSendWhisper then pcall(BNSendWhisper, cv.bn, text) end
    else
        pcall(SendChatMessage, text, "WHISPER", nil, cv.name)
    end
end

----------------------------------------------------------------------
-- 창
----------------------------------------------------------------------
local W, H, LW = 480, 470, 60
local function Box(p, r, col, a, layer, sub)
    local o = ns.RoundRect(p, r, col, layer or "BACKGROUND", sub or 0, 0)
    o:SetColor(col, a or 1)
    return o
end
local function Pill(parent, text, w, onClick)
    local b = CreateFrame("Button", nil, parent); b:SetSize(w or 60, 22)
    b.bg = Box(b, 11, { 0.18, 0.14, 0.15 }, 1)
    b.fs = ns.Font(b, 11); b.fs:SetPoint("CENTER"); b.fs:SetText(text)
    b:SetScript("OnEnter", function(s) s.bg:SetColor({ 0.26, 0.19, 0.21 }, 1) end)
    b:SetScript("OnLeave", function(s) s.bg:SetColor(s.on and PK or { 0.18, 0.14, 0.15 }, 1) end)
    b:SetScript("OnClick", onClick)
    function b:SetOn(on) self.on = on; self.bg:SetColor(on and PK or { 0.18, 0.14, 0.15 }, 1); local c = on and { 0.16, 0.08, 0.10 } or C.tx; self.fs:SetTextColor(c[1], c[2], c[3]) end
    function b:Fit() self:SetWidth(math.max(34, self.fs:GetStringWidth() + 18)) end
    return b
end
local function Avatar(parent, size)
    local a = CreateFrame("Frame", nil, parent); a:SetSize(size, size)
    a.c = a:CreateTexture(nil, "ARTWORK"); a.c:SetTexture(ns.MEDIA .. "circle"); a.c:SetAllPoints()
    a.fs = ns.Font(a, math.floor(size * 0.42), { 0.11, 0.07, 0.08 }); a.fs:SetShadowColor(0, 0, 0, 0); a.fs:SetPoint("CENTER", 0, 0)
    a.dotR = a:CreateTexture(nil, "OVERLAY", nil, 1); a.dotR:SetTexture(ns.MEDIA .. "circle"); a.dotR:SetSize(11, 11); a.dotR:SetPoint("BOTTOMRIGHT", 2, -2)
    a.dotR:SetVertexColor(0.09, 0.06, 0.06, 1)
    a.dot = a:CreateTexture(nil, "OVERLAY", nil, 2); a.dot:SetTexture(ns.MEDIA .. "circle"); a.dot:SetSize(7, 7); a.dot:SetPoint("CENTER", a.dotR, "CENTER")
    function a:Set(cv, info)
        local col = cv.bn and BN or ClassCol(cv.cls or info.cls)
        self.c:SetVertexColor(col[1], col[2], col[3], 1)
        self.fs:SetText(cv.bn and "B" or First(Short(cv.name)))
        if info.online == nil then self.dot:Hide(); self.dotR:Hide()
        else
            self.dot:Show(); self.dotR:Show()
            if info.online then self.dot:SetVertexColor(GREEN[1], GREEN[2], GREEN[3], 1) else self.dot:SetVertexColor(0.42, 0.36, 0.37, 1) end
        end
    end
    return a
end
local function NameOf(cv, info)
    if cv.bn then
        local n = cv.name or "?"
        return n .. ((info and info.char) and ("  |cff9ab8e0" .. info.char .. "|r") or "")
    end
    return Short(cv.name) or "?"
end

-- 목록에 보일 대화 (고정 먼저 · 최근 순 · 탭 · 검색)
local tab = "all"
local function ListConvs()
    local d, q = DB(), F and F.search:GetText() or ""
    q = (Secret(q) and "" or q):lower()
    local pins, rest = {}, {}
    for key, cv in pairs(d.convs) do
        local info = Info(cv)
        local ok = true
        if tab == "friend" then ok = info.friend or info.bn
        elseif tab == "guild" then ok = info.guild
        elseif tab == "bn" then ok = cv.bn ~= nil end
        if ok and q ~= "" then
            local hit = (type(cv.name) == "string" and not Secret(cv.name) and cv.name:lower():find(q, 1, true))
            if not hit then
                for _, l in ipairs(cv.lines) do if type(l.x) == "string" and not Secret(l.x) and l.x:lower():find(q, 1, true) then hit = true break end end
            end
            ok = hit
        end
        if ok then
            local e = { key = key, cv = cv, info = info }
            if d.pins[key] then pins[#pins + 1] = e else rest[#rest + 1] = e end
        end
    end
    local by = function(a, b) return (a.cv.t or 0) > (b.cv.t or 0) end
    table.sort(pins, by); table.sort(rest, by)
    return pins, rest
end

-- 색 테마 (허브에서 고르기): 르엘 로즈 · 카톡 하늘 · 딸기우유 · 블랙 글래스
local THEMES = {
    rose  = { win = { 0.114, 0.078, 0.098 }, wa = 0.98, edge = { 0.95, 0.70, 0.76 }, ea = 0.75, lc = { 0.082, 0.055, 0.07 }, la = 1,
              you = { 0.231, 0.165, 0.20 }, youT = { 0.95, 0.90, 0.89 }, me = { 0.95, 0.70, 0.76 }, ma = 1, meT = { 0.16, 0.08, 0.10 },
              inp = { 0.07, 0.043, 0.055 }, ia = 1, tx = { 0.95, 0.90, 0.89 }, dim = { 0.66, 0.57, 0.56 }, line = { 0.95, 0.70, 0.76, 0.18 },
              ic = { 0.85, 0.77, 0.76 }, btn = { 0.18, 0.14, 0.15 }, sel = { 1, 1, 1 } },
    kakao = { win = { 0.698, 0.780, 0.851 }, wa = 0.98, edge = { 0.56, 0.66, 0.75 }, ea = 1, lc = { 0.608, 0.702, 0.784 }, la = 1,
              you = { 1, 1, 1 }, youT = { 0.13, 0.13, 0.13 }, me = { 1, 0.90, 0 }, ma = 1, meT = { 0.13, 0.13, 0.13 },
              inp = { 1, 1, 1 }, ia = 1, tx = { 0.13, 0.13, 0.13 }, dim = { 0.30, 0.38, 0.45 }, line = { 0.45, 0.56, 0.66, 0.5 },
              ic = { 0.24, 0.31, 0.37 }, btn = { 0.86, 0.90, 0.94 }, sel = { 0.12, 0.18, 0.23 }, name = { 0.12, 0.18, 0.23 } },
    berry = { win = { 0.992, 0.890, 0.918 }, wa = 0.98, edge = { 0.96, 0.55, 0.73 }, ea = 1, lc = { 0.976, 0.816, 0.863 }, la = 1,
              you = { 1, 1, 1 }, youT = { 0.29, 0.16, 0.20 }, me = { 0.878, 0.353, 0.525 }, ma = 1, meT = { 1, 1, 1 },
              inp = { 1, 1, 1 }, ia = 1, tx = { 0.29, 0.16, 0.20 }, dim = { 0.62, 0.43, 0.49 }, line = { 0.96, 0.55, 0.73, 0.35 },
              ic = { 0.69, 0.38, 0.48 }, btn = { 0.98, 0.85, 0.89 }, sel = { 0.76, 0.25, 0.42 }, name = { 0.76, 0.25, 0.42 } },
    glass = { win = { 0.04, 0.04, 0.047 }, wa = 0.82, edge = { 1, 1, 1 }, ea = 0.18, lc = { 0, 0, 0 }, la = 0.35,
              you = { 0.165, 0.165, 0.18 }, youT = { 0.93, 0.93, 0.93 }, me = { 0.95, 0.70, 0.76 }, ma = 0.22, meT = { 0.95, 0.70, 0.76 },
              inp = { 1, 1, 1 }, ia = 0.06, tx = { 0.93, 0.93, 0.93 }, dim = { 0.54, 0.54, 0.56 }, line = { 1, 1, 1, 0.08 },
              ic = { 0.8, 0.8, 0.8 }, btn = { 0.16, 0.16, 0.18 }, sel = { 0.95, 0.70, 0.76 }, name = { 1, 1, 1 } },
}
local function TH() return THEMES[ns.db and DB().theme or "rose"] or THEMES.rose end

local function IconBtn(parent, size, tex, onClick, col)
    local b = CreateFrame("Button", nil, parent); b:SetSize(size, size)
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetTexture(ns.MEDIA .. "circle"); b.bg:SetAllPoints()
    b.bg:SetVertexColor(0.18, 0.14, 0.15, 1)
    b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetTexture(ns.MEDIA .. tex); b.ic:SetSize(size * 0.58, size * 0.58); b.ic:SetPoint("CENTER")
    col = col or PK; b.ic:SetVertexColor(col[1], col[2], col[3], 1)
    b:SetScript("OnEnter", function(s) if not s.on then local c = TH().btn; s.bg:SetVertexColor(c[1] * 0.85 + 0.08, c[2] * 0.85 + 0.05, c[3] * 0.85 + 0.06, 1) end end)
    b:SetScript("OnLeave", function(s) if not s.on then local c = TH().btn; s.bg:SetVertexColor(c[1], c[2], c[3], 1) end end)
    b:SetScript("OnClick", onClick)
    return b
end

local function Build()
    F = CreateFrame("Frame", "LeelUI_Messenger", UIParent)
    F:SetSize(W, H); F:SetFrameStrata("HIGH"); F:SetToplevel(true); F:SetClampedToScreen(true)
    local pos = DB().pos
    if pos then F:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else F:SetPoint("CENTER", 0, 40) end
    F:EnableMouse(true); F:SetMovable(true); F:RegisterForDrag("LeftButton")
    F:SetScript("OnDragStart", F.StartMoving)
    F:SetScript("OnDragStop", function(s) s:StopMovingOrSizing(); local p, _, rp, x, y = s:GetPoint(); DB().pos = { p, rp, x, y } end)
    tinsert(UISpecialFrames, "LeelUI_Messenger")
    F.edgeBg = Box(F, 16, { 0.95, 0.70, 0.76 }, 0.4, "BACKGROUND", 0)
    F.innerBg = ns.RoundRect(F, 15, { 0.11, 0.075, 0.08 }, "BACKGROUND", 1, 1); F.innerBg:SetColor({ 0.11, 0.075, 0.08 }, 0.98)
    -- 왼쪽: 얼굴만 세로 줄
    local left = CreateFrame("Frame", nil, F); left:SetPoint("TOPLEFT", 1, -1); left:SetPoint("BOTTOMLEFT", 1, 1); left:SetWidth(LW)
    local lb = left:CreateTexture(nil, "BACKGROUND", nil, 2); lb:SetColorTexture(0.075, 0.05, 0.055, 1); lb:SetPoint("TOPLEFT", 14, 0); lb:SetPoint("BOTTOMRIGHT")
    local lb2 = ns.RoundRect(left, 15, { 0.075, 0.05, 0.055 }, "BACKGROUND", 2, 0); lb2:SetColor({ 0.075, 0.05, 0.055 }, 1)
    F.left = left; F.lb, F.lb2 = lb, lb2
    F.rows = {}
    for i = 1, 8 do
        local r = CreateFrame("Button", nil, left); r:SetSize(38, 38)
        r.sel = r:CreateTexture(nil, "BACKGROUND", nil, 3); r.sel:SetTexture(ns.MEDIA .. "circle"); r.sel:SetSize(42, 42); r.sel:SetPoint("CENTER")
        r.sel:SetVertexColor(1, 1, 1, 1)
        r.gap = r:CreateTexture(nil, "BACKGROUND", nil, 4); r.gap:SetTexture(ns.MEDIA .. "circle"); r.gap:SetSize(37, 37); r.gap:SetPoint("CENTER")
        r.gap:SetVertexColor(0.075, 0.05, 0.055, 1)
        r.av = Avatar(r, 32); r.av:SetPoint("CENTER")
        r.badge = CreateFrame("Frame", nil, r); r.badge:SetSize(18, 14); r.badge:SetPoint("CENTER", r, "TOPRIGHT", -3, -3)
        r.badge:SetFrameLevel(r.av:GetFrameLevel() + 3)
        Box(r.badge, 7, { 1, 0.35, 0.45 }, 1, "ARTWORK", 0)
        r.badge.fs = ns.Font(r.badge, 9.5, { 1, 1, 1 }); r.badge.fs:SetPoint("CENTER", 0, 0)
        r.pin = r:CreateTexture(nil, "OVERLAY", nil, 5); r.pin:SetTexture(ns.MEDIA .. "pin"); r.pin:SetSize(11, 11); r.pin:SetPoint("CENTER", r, "BOTTOMLEFT", 4, 4)
        r.pin:SetVertexColor(PK[1], PK[2], PK[3], 1)
        r:SetScript("OnClick", function(s) sel = s.key; F.ofs = 0; Paint(); F.input:SetFocus() end)
        r:SetScript("OnEnter", function(s)
            local cv = DB().convs[s.key]; if not cv then return end
            GameTooltip:SetOwner(s, "ANCHOR_RIGHT"); GameTooltip:SetText(NameOf(cv, Info(cv))); GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r:Hide(); F.rows[i] = r
    end
    left:EnableMouseWheel(true)
    left:SetScript("OnMouseWheel", function(_, d) F.listOfs = math.max(0, (F.listOfs or 0) - d); Paint() end)
    F.findB = IconBtn(left, 28, "hb_search", function()
        F.find = not F.find
        if not F.find then F.search:SetText("") end
        Paint(); if F.find then F.search:SetFocus() end
    end, DIM)
    F.findB:SetPoint("BOTTOM", 0, 12)
    -- 오른쪽
    local R = CreateFrame("Frame", nil, F); R:SetPoint("TOPLEFT", LW + 16, -12); R:SetPoint("BOTTOMRIGHT", -16, 12)
    F.R = R
    -- 오른쪽 위: ≡ 메뉴 · x 닫기 (가는 선 · 마우스를 올리면 둘레에 둥근 판)
    F.lineBtns = {}
    local function LineBtn(lines)
        local b = CreateFrame("Button", nil, F); b:SetSize(24, 24)
        b.hl = b:CreateTexture(nil, "BACKGROUND", nil, 3); b.hl:SetTexture(ns.MEDIA .. "circle"); b.hl:SetAllPoints()
        b.hl:SetVertexColor(0.26, 0.19, 0.21, 1); b.hl:Hide()
        b.ln = {}
        for _, l in ipairs(lines) do
            local t = b:CreateTexture(nil, "ARTWORK"); t:SetColorTexture(1, 1, 1, 1); t:SetSize(l[1], l[2])
            t:SetPoint("CENTER", 0, l[3] or 0); if l[4] then t:SetRotation(l[4]) end
            b.ln[#b.ln + 1] = t
        end
        b:SetScript("OnEnter", function(s) s.hl:Show(); for _, t in ipairs(s.ln) do t:SetVertexColor(PK[1], PK[2], PK[3], 1) end end)
        b:SetScript("OnLeave", function(s) s.hl:Hide(); local c = TH().ic; for _, t in ipairs(s.ln) do t:SetVertexColor(c[1], c[2], c[3], 1) end end)
        F.lineBtns[#F.lineBtns + 1] = b
        return b
    end
    local close = LineBtn({ { 13, 1.8, 0, math.pi / 4 }, { 13, 1.8, 0, -math.pi / 4 } }); close:SetPoint("TOPRIGHT", -10, -14)
    close:SetScript("OnClick", function() F:Hide() end)
    F.av = Avatar(R, 32); F.av:SetPoint("TOPLEFT", 0, -2)
    F.name = ns.Font(R, 13.5); F.name:SetPoint("TOPLEFT", F.av, "TOPRIGHT", 9, -1); F.name:SetJustifyH("LEFT")
    F.sub = ns.Font(R, 10, DIM); F.sub:SetPoint("TOPLEFT", F.av, "TOPRIGHT", 9, -19); F.sub:SetJustifyH("LEFT"); F.sub:SetWordWrap(false); F.sub:SetWidth(W - LW - 120)
    -- ··· 메뉴: 초대 · 친구 · 고정 · 지우기
    local mb = LineBtn({ { 12, 1.6, 4 }, { 12, 1.6, 0 }, { 12, 1.6, -4 } }); mb:SetPoint("RIGHT", close, "LEFT", -4, 0)
    F.menuB = mb
    local menu = CreateFrame("Frame", nil, F); menu:SetFrameStrata("DIALOG"); menu:SetSize(118, 10); menu:SetPoint("TOPRIGHT", mb, "BOTTOMRIGHT", 4, -4)
    Box(menu, 10, { 0.95, 0.70, 0.76 }, 0.6, "BACKGROUND", 0)
    local mi = ns.RoundRect(menu, 9, { 0.10, 0.065, 0.07 }, "BACKGROUND", 1, 1); mi:SetColor({ 0.10, 0.065, 0.07 }, 0.98)
    menu:EnableMouse(true); menu:Hide(); F.menu = menu
    menu.items = {}
    local function Item(key, label, fn, red)
        local it = CreateFrame("Button", nil, menu); it:SetSize(110, 24)
        it.hl = it:CreateTexture(nil, "BACKGROUND", nil, 3); it.hl:SetColorTexture(1, 1, 1, 0.07); it.hl:SetAllPoints(); it.hl:Hide()
        it.fs = ns.Font(it, 11.5, red and { 1, 0.6, 0.6 } or C.tx); it.fs:SetPoint("LEFT", 10, 0); it.fs:SetText(L(label))
        it:SetScript("OnEnter", function(s) s.hl:Show() end); it:SetScript("OnLeave", function(s) s.hl:Hide() end)
        it:SetScript("OnClick", function() menu:Hide(); fn() end)
        it.key = key; menu.items[#menu.items + 1] = it
        return it
    end
    F.bInv = Item("inv", "파티 초대", function()
        local cv = sel and DB().convs[sel]; if not cv or cv.bn then return end
        local inv = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
        if inv then pcall(inv, cv.name) end
    end)
    F.bFr = Item("fr", "친구 추가", function()
        local cv = sel and DB().convs[sel]; if not cv or cv.bn then return end
        if C_FriendList and C_FriendList.AddFriend then pcall(C_FriendList.AddFriend, Short(cv.name)) end
    end)
    F.bPin = Item("pin", "맨 앞에 고정", function() if sel then DB().pins[sel] = not DB().pins[sel] or nil; Paint(); if PaintPill then PaintPill() end end end)
    F.bDel = Item("del", "대화 지우기", function()
        if not sel then return end
        DB().convs[sel] = nil; DB().pins[sel] = nil; sel = nil; Paint(); if PaintPill then PaintPill() end
    end, true)
    mb:SetScript("OnClick", function()
        if menu:IsShown() then menu:Hide(); return end
        local y = -5
        for _, it in ipairs(menu.items) do
            if it.show ~= false then it:ClearAllPoints(); it:SetPoint("TOPLEFT", 4, y); it:Show(); y = y - 24 else it:Hide() end
        end
        menu:SetHeight(-y + 5); menu:Show()
    end)
    -- 찾기 칸 (🔍 누르면 머리줄 자리에)
    local sb = CreateFrame("EditBox", nil, R); sb:SetHeight(28); sb:SetPoint("TOPLEFT", 0, -4); sb:SetPoint("TOPRIGHT", -64, -4)
    sb:SetAutoFocus(false); sb:SetFont(ns.FONT, 11.5, ""); sb:SetTextInsets(12, 10, 0, 0); sb:SetTextColor(C.tx[1], C.tx[2], C.tx[3])
    F.sbBg = Box(sb, 14, { 0.05, 0.03, 0.035 }, 1)
    sb.ph = ns.Font(sb, 11, DIM); sb.ph:SetPoint("LEFT", 12, 0); sb.ph:SetText(L("이름 · 말 찾기"))
    sb:SetScript("OnTextChanged", function(s) s.ph:SetShown(s:GetText() == ""); Paint() end)
    sb:SetScript("OnEscapePressed", function(s) s:SetText(""); s:ClearFocus(); F.find = nil; Paint() end)
    sb:SetScript("OnEnterPressed", function(s) s:ClearFocus() end)
    sb:Hide(); F.search = sb
    local line = R:CreateTexture(nil, "ARTWORK"); line:SetColorTexture(1, 1, 1, 0.05); F.line = line; line:SetHeight(1); line:SetPoint("TOPLEFT", 0, -48); line:SetPoint("TOPRIGHT", 0, -48)
    -- 말풍선 칸
    local msg = CreateFrame("Frame", nil, R); msg:SetPoint("TOPLEFT", 4, -54); msg:SetPoint("BOTTOMRIGHT", -4, 52); msg:SetClipsChildren(true)
    msg:EnableMouseWheel(true)
    msg:SetScript("OnMouseWheel", function(_, d) F.ofs = math.max(0, (F.ofs or 0) + d); Paint() end)
    F.msg = msg
    F.bub = {}
    for i = 1, 22 do
        local b = CreateFrame("Frame", nil, msg)
        b.bg = Box(b, 14, { 0.18, 0.14, 0.15 }, 1)
        b.fs = b:CreateFontString(nil, "OVERLAY"); b.fs:SetFont(ns.FONT, 12, ""); b.fs:SetJustifyH("LEFT"); b.fs:SetWordWrap(true); b.fs:SetSpacing(3)
        b.fs:SetPoint("TOPLEFT", 13, -8)
        b.time = ns.Font(msg, 9, DIM)
        b:SetHyperlinksEnabled(true)
        b:SetScript("OnHyperlinkEnter", function(s, link) if ns.ChatLinkParse and ns.ChatLinkParse(link) then return end; GameTooltip:SetOwner(s, "ANCHOR_CURSOR"); pcall(GameTooltip.SetHyperlink, GameTooltip, link); GameTooltip:Show() end)
        b:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
        b:SetScript("OnHyperlinkClick", function(_, link, text, btn) if SetItemRef then pcall(SetItemRef, link, text, btn) end end)
        b:Hide(); b.time:Hide(); F.bub[i] = b
    end
    F.sys = {}
    for i = 1, 8 do local s = ns.Font(msg, 10, DIM); s:Hide(); F.sys[i] = s end
    F.more = ns.Font(msg, 9.5, DIM); F.more:SetPoint("TOP", 0, -2); F.more:SetAlpha(0.6)
    F.hello = ns.Font(msg, 12, DIM); F.hello:SetPoint("CENTER"); F.hello:SetText(L("왼쪽 얼굴을 고르거나\n귓말이 오면 여기 나와요"))
    -- 빠른 답장 (입력칸 옆 웃는 얼굴을 누르면 위로)
    F.quick = {}
    for i = 1, 5 do
        local b = Pill(R, "", 60, function(s) if s.text then Send(s.text) end; F.qOpen = nil; Paint() end)
        b:SetFrameLevel(msg:GetFrameLevel() + 10)
        b:Hide(); F.quick[i] = b
    end
    -- 입력칸: [웃는 얼굴] ...글... [보내기 ↑]
    local ib = CreateFrame("EditBox", nil, R); ib:SetHeight(34); ib:SetPoint("BOTTOMLEFT", 0, 2); ib:SetPoint("BOTTOMRIGHT", 0, 2)
    ib:SetAutoFocus(false); ib:SetFont(ns.FONT, 12, ""); ib:SetTextInsets(40, 42, 0, 0); ib:SetTextColor(C.tx[1], C.tx[2], C.tx[3])
    ib:SetMaxLetters(255); ib:SetAltArrowKeyMode(false)
    F.ibBg = Box(ib, 17, { 0.05, 0.03, 0.035 }, 1)
    ib.ph = ns.Font(ib, 11.5, DIM); ib.ph:SetPoint("LEFT", 40, 0)
    ib:SetScript("OnTextChanged", function(s) s.ph:SetShown(s:GetText() == "") end)
    ib:SetScript("OnEnterPressed", function(s) local t = s:GetText(); if t ~= "" then Send(t); hist[#hist + 1] = t; histAt = #hist + 1; s:SetText("") end end)
    ib:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)
    ib:SetScript("OnArrowPressed", function(s, key)
        if #hist == 0 then return end
        if key == "UP" then histAt = math.max(1, (histAt or #hist + 1) - 1)
        elseif key == "DOWN" then histAt = math.min(#hist + 1, (histAt or #hist) + 1) else return end
        s:SetText(hist[histAt] or ""); s:SetCursorPosition(#(hist[histAt] or ""))
    end)
    F.input = ib
    F.qB = IconBtn(ib, 26, "ci_emote", function() F.qOpen = not F.qOpen; Paint() end)
    F.qB:SetPoint("LEFT", 5, 0)
    local send = IconBtn(ib, 26, "ci_send", function() local t = ib:GetText(); if t ~= "" then Send(t); hist[#hist + 1] = t; histAt = #hist + 1; ib:SetText("") end end, { 0.16, 0.08, 0.10 })
    send.on = true; send.bg:SetVertexColor(PK[1], PK[2], PK[3], 1); F.send = send
    send:SetPoint("RIGHT", -5, 0)
    F:SetScript("OnShow", function() if sel and DB().convs[sel] then DB().convs[sel].unread = 0 end; Paint(); if PaintPill then PaintPill() end end)
    F:SetScript("OnHide", function() F.input:ClearFocus(); F.menu:Hide(); F.qOpen = nil; if PaintPill then PaintPill() end end)
    F:Hide()
end

local function Ago(t)
    if not t then return "" end
    local d = Now() - t
    if d < 86400 and date("%d", t) == date("%d") then return date("%H:%M", t) end
    if d < 172800 then return L("어제") end
    return date("%m/%d", t)
end
local function DayLabel(t)
    if date("%Y%m%d", t) == date("%Y%m%d") then return L("오늘") end
    if date("%Y%m%d", t) == date("%Y%m%d", Now() - 86400) then return L("어제") end
    return date("%m월 %d일", t)
end

local function ApplyTheme()
    local t = TH()
    if F.themeOn == t then return end
    F.themeOn = t
    F.edgeBg:SetColor(t.edge, t.ea); F.innerBg:SetColor(t.win, t.wa)
    F.lb:SetColorTexture(t.lc[1], t.lc[2], t.lc[3], t.la); F.lb2:SetColor(t.lc, t.la)
    for _, r in ipairs(F.rows) do r.gap:SetVertexColor(t.win[1], t.win[2], t.win[3], 1); r.sel:SetVertexColor(t.sel[1], t.sel[2], t.sel[3], 1) end
    F.sbBg:SetColor(t.inp, math.max(t.ia, 0.5)); F.ibBg:SetColor(t.inp, t.ia)
    F.line:SetColorTexture(t.line[1], t.line[2], t.line[3], t.line[4])
    F.input:SetTextColor(t.tx[1], t.tx[2], t.tx[3]); F.search:SetTextColor(t.tx[1], t.tx[2], t.tx[3])
    for _, fs in ipairs({ F.input.ph, F.search.ph, F.sub, F.more, F.hello }) do fs:SetTextColor(t.dim[1], t.dim[2], t.dim[3]) end
    for _, s in ipairs(F.sys) do s:SetTextColor(t.dim[1], t.dim[2], t.dim[3]) end
    for _, b in ipairs(F.bub) do b.time:SetTextColor(t.dim[1], t.dim[2], t.dim[3]) end
    for _, b in ipairs(F.lineBtns) do for _, x in ipairs(b.ln) do x:SetVertexColor(t.ic[1], t.ic[2], t.ic[3], 1) end end
    F.findB.bg:SetVertexColor(t.btn[1], t.btn[2], t.btn[3], 1); F.findB.ic:SetVertexColor(t.dim[1], t.dim[2], t.dim[3], 1)
    F.qB.ic:SetVertexColor(t.ic[1], t.ic[2], t.ic[3], 1)
    local glass = t.ma < 1
    F.send.bg:SetVertexColor(t.me[1], t.me[2], t.me[3], 1)
    F.send.ic:SetVertexColor(glass and 0.16 or t.meT[1], glass and 0.08 or t.meT[2], glass and 0.10 or t.meT[3], 1)
end
ns.MsgrTheme = function() if F then F.themeOn = nil; if F:IsShown() then Paint() end end end

Paint = function()
    if not F then return end
    local d = DB()
    ApplyTheme()
    local t = TH()
    -- 얼굴 줄 (고정 먼저 · 최근 순)
    local pins, rest = ListConvs()
    if not sel or not d.convs[sel] then sel = (pins[1] or rest[1] or {}).key end
    local list = {}
    for _, e in ipairs(pins) do list[#list + 1] = e end
    for _, e in ipairs(rest) do list[#list + 1] = e end
    local fit = math.max(1, math.floor((H - 70) / 52))
    F.listOfs = math.max(0, math.min(F.listOfs or 0, #list - fit))
    for _, r in ipairs(F.rows) do r:Hide() end
    for k = 1, math.min(fit, #F.rows) do
        local e = list[F.listOfs + k]
        if not e then break end
        local r = F.rows[k]
        r.key = e.key
        r:ClearAllPoints(); r:SetPoint("TOP", F.left, "TOP", 0, -16 - (k - 1) * 52)
        r.av:Set(e.cv, e.info)
        local on = sel == e.key
        r.sel:SetShown(on); r.gap:SetShown(on)
        r.badge:SetShown((e.cv.unread or 0) > 0); r.badge.fs:SetText(e.cv.unread or 0)
        r.pin:SetShown(d.pins[e.key] and true or false)
        r:SetAlpha(on and 1 or ((e.info.online == false) and 0.5 or 0.8))
        r:Show()
    end
    F.search:SetShown(F.find and true or false)
    -- 대화
    local cv = sel and d.convs[sel]
    for _, b in ipairs(F.bub) do b:Hide(); b.time:Hide() end
    for _, s in ipairs(F.sys) do s:Hide() end
    F.more:Hide()
    local hasCv = cv ~= nil
    local head = hasCv and not F.find
    F.av:SetShown(head); F.name:SetShown(head); F.sub:SetShown(head); F.menuB:SetShown(hasCv)
    if not hasCv then F.menu:Hide() end
    F.hello:SetShown(not hasCv)
    for _, b in ipairs(F.quick) do b:Hide() end
    if not cv then F.input.ph:SetText(L("받는 사람을 먼저 골라요")); return end
    cv.unread = 0
    local info = Info(cv)
    F.av:Set(cv, info)
    F.name:SetText(NameOf(cv, info))
    local nc = t.name or (cv.bn and BN or ClassCol(cv.cls or info.cls)); F.name:SetTextColor(nc[1], nc[2], nc[3])
    local parts = {}
    if info.lv and info.lv > 0 then parts[#parts + 1] = info.lv .. L("레벨") end
    local cls = cv.cls or info.cls
    if cls and LOCALIZED_CLASS_NAMES_MALE then parts[#parts + 1] = LOCALIZED_CLASS_NAMES_MALE[cls] end
    if info.zone and info.zone ~= "" then parts[#parts + 1] = info.zone end
    if info.online == false then parts[#parts + 1] = "|cff8a7a78" .. L("접속 끊김") .. "|r"
    elseif info.online then parts[#parts + 1] = "|cff7fe0a0" .. L("접속 중") .. "|r" end
    if info.guild then parts[#parts + 1] = L("길드") elseif info.friend then parts[#parts + 1] = L("친구") end
    F.sub:SetText(table.concat(parts, " · "))
    F.bInv.show = not cv.bn; F.bFr.show = not cv.bn and not info.friend
    F.bPin.fs:SetText(d.pins[sel] and L("고정 풀기") or L("맨 앞에 고정"))
    F.input.ph:SetText((L("%s에게…")):format(Short(cv.name) or "?"))
    -- 말풍선: 아래(최신)부터 위로
    local mw = F.msg:GetWidth() or (W - LW - 24)
    local maxW = math.floor(mw * 0.72)
    local top = F.msg:GetHeight() or 260
    local yy = 6
    local n = #cv.lines
    F.ofs = math.max(0, math.min(F.ofs or 0, math.max(0, n - 1)))
    local bi, si = 0, 0
    local i = n - F.ofs
    local function SysLine(text)
        si = si + 1; local s = F.sys[si]; if not s then return false end
        s:ClearAllPoints(); s:SetPoint("BOTTOM", F.msg, "BOTTOM", 0, yy); s:SetText(text); s:Show()
        yy = yy + 20
        return true
    end
    while i >= 1 do
        local l = cv.lines[i]
        if l.sys then
            if not SysLine("— " .. (l.x or "") .. " —") then break end
        else
            bi = bi + 1; local b = F.bub[bi]; if not b then break end
            b.fs:SetWidth(maxW - 26); b.fs:SetText(l.x or "")
            if ns.ChatLinkify and not Secret(l.x) then      -- 디스코드 · 웹 주소를 누를 수 있게
                local okL, tL = pcall(ns.ChatLinkify, l.x, not l.me and Short(cv.name) or nil)
                if okL and tL and tL ~= l.x then b.fs:SetText(tL) end
            end
            local w, h = maxW - 26, 30
            if not Secret(l.x) then
                local uw = b.fs.GetUnboundedStringWidth and b.fs:GetUnboundedStringWidth() or b.fs:GetStringWidth()
                if type(uw) == "number" and not Secret(uw) then w = math.min(maxW - 26, math.ceil(uw) + 2) end
                b.fs:SetWidth(w)
                local sh = b.fs:GetStringHeight()
                if type(sh) == "number" and not Secret(sh) then h = sh end
            end
            local bw, bh = w + 26, h + 16
            if yy + bh > top then bi = bi - 1; break end
            b:SetSize(bw, bh); b:ClearAllPoints()
            b.time:ClearAllPoints()
            if l.me then
                b:SetPoint("BOTTOMRIGHT", F.msg, "BOTTOMRIGHT", -2, yy)
                b.bg:SetColor(t.me, t.ma); b.fs:SetTextColor(t.meT[1], t.meT[2], t.meT[3])
                b.time:SetPoint("BOTTOMRIGHT", b, "BOTTOMLEFT", -6, 3)
            else
                b:SetPoint("BOTTOMLEFT", F.msg, "BOTTOMLEFT", 2, yy)
                b.bg:SetColor(t.you, 1); b.fs:SetTextColor(t.youT[1], t.youT[2], t.youT[3])
                b.time:SetPoint("BOTTOMLEFT", b, "BOTTOMRIGHT", 6, 3)
            end
            b.time:SetText(date("%H:%M", l.t or Now()))
            -- 같은 사람이 같은 분에 이어 말하면 시간은 마지막 말에만
            local nx = cv.lines[i + 1]
            local same = nx and not nx.sys and (nx.me and true or false) == (l.me and true or false) and date("%H%M", nx.t or 0) == date("%H%M", l.t or 0)
            if l.fail then
                -- 상대가 접속해 있지 않아서 안 간 말: 흐리게 + 빨간 "안 보내짐"
                b:SetAlpha(0.55); b.time:SetText("|cffff8a8a" .. L("안 보내짐") .. "|r"); same = false
            else b:SetAlpha(1) end
            b:Show(); b.time:SetShown(not same)
            local up = cv.lines[i - 1]
            yy = yy + bh + ((up and not up.sys and (up.me and true or false) == (l.me and true or false)) and 6 or 14)
        end
        -- 날짜가 바뀌는 곳 (위쪽 줄과 날이 다르면) · 맨 위 줄 위에도
        local prev = cv.lines[i - 1]
        if (not prev) or date("%Y%m%d", prev.t or 0) ~= date("%Y%m%d", l.t or 0) then
            if yy + 20 > top or not SysLine(DayLabel(l.t or Now())) then break end
        end
        i = i - 1
    end
    if i > 1 then F.more:SetText((L("위에 %d줄 더 · 휠")):format(i - 1)); F.more:Show() end
    -- 빠른 답장
    local qx = 0
    F.qB.on = F.qOpen and true or nil
    F.qB.bg:SetVertexColor(F.qOpen and t.me[1] or t.btn[1], F.qOpen and t.me[2] or t.btn[2], F.qOpen and t.me[3] or t.btn[3], 1)
    for k, b in ipairs(F.quick) do
        local t = d.quick[k]
        if F.qOpen and t and t ~= "" then
            b.text = t; b.fs:SetText(t); b:Fit()
            b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", F.R, "BOTTOMLEFT", qx, 46)
            qx = qx + b:GetWidth() + 5
            b:SetShown(qx < (F.R:GetWidth() or 360))
        end
    end
end

local function Open(key)
    if not F then Build() end
    if key then sel = key end
    F:Show(); Paint()
end
ns.MsgrOpen = Open
ns.MsgrKeyOf = function(n) local ok, k = pcall(KeyOfName, n); return ok and k or nil end

----------------------------------------------------------------------
-- 채팅창 위 얼굴 줄 (B안)
--   귓말 온 순간 = 하트 박동(두근두근 ×2) · 안 읽음 = 분홍 고리가 계속 퍼짐 + 숫자
--   마우스 = 이름 · 레벨 · 직업 · 위치 · 클릭 = 큰 메신저 · 오른쪽 클릭 = 줄에서 빼기
--   넘치면 읽은 사람 얼굴부터 작아지고 · 그래도 넘치면 +N · 고정한 사람은 맨 앞 📌
----------------------------------------------------------------------
local strip
local beatAt = {}          -- 박동 시작 시각
local SIZES = { s = 20, m = 24, l = 28 }
local AGES = { hour = 3600, day = 86400, never = 0 }
local function SDB()
    local d = DB()
    if d.strip == nil then d.strip = true end
    d.stripSize = SIZES[d.stripSize] and d.stripSize or "m"
    d.stripPos = (d.stripPos == "down") and "down" or "up"
    d.stripAge = AGES[d.stripAge] and d.stripAge or "day"
    d.hidden = d.hidden or {}
    return d
end
ns.MsgrSDB = SDB

-- 하트 박동 (M): 시각(초) → 크기 · 빛
local BEAT = { { 0, .3, 0 }, { .16, 1.35, 1 }, { .29, 1.05, .4 }, { .39, 1.4, 1 }, { .57, 1, .1 }, { .62, 1, 0 },
               { .88, 1.3, .8 }, { .99, 1.05, .3 }, { 1.09, 1.35, .8 }, { 1.3, 1, .1 }, { 1.36, 1, 0 } }
local BEATLEN = 1.36
local function BeatAt(t)
    if t >= BEATLEN then return 1, 0 end
    for i = 2, #BEAT do
        local p, q = BEAT[i - 1], BEAT[i]
        if t <= q[1] then
            local f = (t - p[1]) / (q[1] - p[1])
            return p[2] + (q[2] - p[2]) * f, p[3] + (q[3] - p[3]) * f
        end
    end
    return 1, 0
end

local function ClassName(cls)
    return cls and ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cls]) or cls) or nil
end
local function InfoLine(cv)
    local info = Info(cv)
    local nm = NameOf(cv, info)
    local col = cv.bn and BN or ClassCol(cv.cls or info.cls)
    local parts = { ("|cff%02x%02x%02x%s|r"):format(math.floor(col[1] * 255), math.floor(col[2] * 255), math.floor(col[3] * 255), nm) }
    local lv, cn = info.lv, ClassName(cv.cls or info.cls)
    if lv and lv ~= 0 and cn then parts[#parts + 1] = lv .. " " .. cn
    elseif cn then parts[#parts + 1] = cn
    elseif lv and lv ~= 0 then parts[#parts + 1] = L("레벨") .. " " .. lv end
    if info.online == false then parts[#parts + 1] = "|cff8a7a78" .. L("접속 끊김") .. "|r"
    elseif type(info.zone) == "string" and info.zone ~= "" and not Secret(info.zone) then parts[#parts + 1] = info.zone end
    return table.concat(parts, "  ·  ")
end

local Layout
local function Tip(b)
    local t = strip.tip
    local cv = DB().convs[b.key]
    if not cv then return end
    t.fs:SetText(InfoLine(cv))
    t:SetSize(t.fs:GetStringWidth() + 22, 24)
    t:ClearAllPoints()
    if SDB().stripPos == "down" then t:SetPoint("TOPLEFT", b, "BOTTOMLEFT", -4, -8)
    else t:SetPoint("BOTTOMLEFT", b, "TOPLEFT", -4, 8) end
    t:Show()
end

local function Face(i)
    local b = strip.faces[i]
    if b then return b end
    local S = 28   -- 그림은 큰 크기로 만들고 SetScale 로 줄여요
    b = CreateFrame("Button", nil, strip); b:SetSize(S, S)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.glow = b:CreateTexture(nil, "BACKGROUND"); b.glow:SetTexture(ns.MEDIA .. "soft_glow"); b.glow:SetPoint("CENTER")
    b.glow:SetVertexColor(1, 0.35, 0.45); b.glow:SetBlendMode("ADD"); b.glow:SetAlpha(0)
    b.pulse = b:CreateTexture(nil, "BORDER"); b.pulse:SetTexture(ns.MEDIA .. "ring_thin"); b.pulse:SetPoint("CENTER")
    b.pulse:SetVertexColor(1, 0.48, 0.58); b.pulse:Hide()
    local h = CreateFrame("Frame", nil, b); h:SetSize(S, S); h:SetPoint("CENTER"); b.h = h
    h.ring = h:CreateTexture(nil, "BACKGROUND"); h.ring:SetTexture(ns.MEDIA .. "circle"); h.ring:SetSize(S + 9, S + 9); h.ring:SetPoint("CENTER")
    h.gap = h:CreateTexture(nil, "BACKGROUND", nil, 1); h.gap:SetTexture(ns.MEDIA .. "circle"); h.gap:SetSize(S + 4, S + 4); h.gap:SetPoint("CENTER")
    h.gap:SetVertexColor(0.11, 0.075, 0.08, 1)
    h.av = Avatar(h, S); h.av:SetPoint("CENTER")
    h.badge = CreateFrame("Frame", nil, h); h.badge:SetSize(17, 15); h.badge:SetPoint("CENTER", h, "TOPRIGHT", -1, -2)
    h.badge:SetFrameLevel(h.av:GetFrameLevel() + 3)
    Box(h.badge, 7.5, { 1, 0.35, 0.45 }, 1, "ARTWORK", 0)
    h.badge.fs = ns.Font(h.badge, 10, { 1, 1, 1 }); h.badge.fs:SetPoint("CENTER", 0, 0)
    h.pin = h:CreateTexture(nil, "OVERLAY", nil, 3); h.pin:SetTexture(ns.MEDIA .. "pin"); h.pin:SetSize(12, 12)
    h.pin:SetPoint("CENTER", h, "BOTTOMLEFT", 3, 3); h.pin:SetVertexColor(PK[1], PK[2], PK[3], 1)
    b:SetScript("OnEnter", function(s) s.hover = true; Tip(s) end)
    b:SetScript("OnLeave", function(s) s.hover = nil; strip.tip:Hide() end)
    b:SetScript("OnClick", function(s, btn)
        strip.tip:Hide()
        if btn == "RightButton" then
            local key = s.key
            SDB().hidden[key] = true
            Layout()
        else
            Open(s.key)
        end
    end)
    strip.faces[i] = b
    return b
end

-- 줄에 보일 사람: 고정 → 안 읽음 → 최근 (오래된 얼굴 · 뺀 사람은 빼고)
local function StripList()
    local d = SDB()
    local age, now = AGES[d.stripAge], Now()
    local pins, un, rest = {}, {}, {}
    for key, cv in pairs(d.convs) do
        local u = (cv.unread or 0) > 0
        if not d.hidden[key] and (d.pins[key] or u or age == 0 or now - (cv.t or 0) < age) then
            if d.pins[key] then pins[#pins + 1] = key elseif u then un[#un + 1] = key else rest[#rest + 1] = key end
        end
    end
    local by = function(a, b) return (d.convs[a].t or 0) > (d.convs[b].t or 0) end
    table.sort(pins, by); table.sort(un, by); table.sort(rest, by)
    return pins, un, rest
end

local function Anchor()
    local d = SDB()
    local f1 = ChatFrame1
    strip:ClearAllPoints()
    if not f1 then strip:SetPoint("BOTTOMLEFT", 20, 300); return 300 end
    local plate = _G.LeelUI_ChatPlate
    local leel = plate and plate:IsShown()
    if d.stripPos == "down" then
        if leel then strip:SetPoint("TOPLEFT", plate, "BOTTOMLEFT", 64, -4) else strip:SetPoint("TOPLEFT", f1, "BOTTOMLEFT", 0, -34) end
    else
        if leel then strip:SetPoint("BOTTOMLEFT", plate, "TOPLEFT", 64, 4) else strip:SetPoint("BOTTOMLEFT", f1, "TOPLEFT", 0, 28) end
    end
    return math.max(120, (f1:GetWidth() or 300))
end

Layout = function()
    if not strip then return end
    local d = SDB()
    if not (On() and d.strip) then strip:Hide(); return end
    local width = Anchor()
    local S = SIZES[d.stripSize]
    local pins, un, rest = StripList()
    local full = {}
    for _, k in ipairs(pins) do full[#full + 1] = k end
    for _, k in ipairs(un) do full[#full + 1] = k end
    -- 넘치면 읽은 사람 얼굴부터 작게 (S → 14) · 그래도 넘치면 +N
    local GAP, PLUSW = 7, 34
    local used = #full * (S + GAP) + 6
    local small, shown = S, #rest
    if #rest > 0 then
        local room = width - used
        small = math.floor(room / #rest) - 4
        if small < 14 then
            small = 14
            shown = math.max(0, math.floor((room - PLUSW) / (small + 4)))
        end
        small = math.min(S, small)
    end
    local list, x = {}, 6
    for _, k in ipairs(full) do list[#list + 1] = { k, S } end
    for i = 1, shown do list[#list + 1] = { rest[i], small } end
    local extra = #rest - shown
    strip:SetSize(width, S + 18)
    for i, e in ipairs(list) do
        local key, sz = e[1], e[2]
        local cv = d.convs[key]
        local b = Face(i)
        b.key, b.sz = key, sz
        local u = (cv.unread or 0) > 0
        b.unread = u
        b:SetSize(sz, sz); b:ClearAllPoints(); b:SetPoint("LEFT", strip, "LEFT", x + (sz < S and 0 or 0), 0)
        x = x + sz + ((sz < S) and 4 or GAP)
        b.base = sz / 28
        local h = b.h
        h.av:Set(cv, Info(cv))
        -- 읽은 사람도 어두운 테를 둘러 배경에 묻히지 않게
        if u then h.ring:SetVertexColor(1, 0.48, 0.58, 1)
        elseif d.pins[key] then h.ring:SetVertexColor(0.95, 0.70, 0.76, 1)
        else h.ring:SetVertexColor(0.30, 0.22, 0.23, 1) end
        h.badge:SetShown(u); h.badge.fs:SetText(cv.unread or "")
        h.badge:SetWidth((cv.unread or 0) > 9 and 22 or 17)
        h.pin:SetShown(d.pins[key] and true or false)
        h:SetAlpha((u or d.pins[key]) and 1 or 0.88)
        b.pulse:SetShown(u)
        b:Show()
    end
    for i = #list + 1, #strip.faces do strip.faces[i]:Hide(); strip.faces[i].key = nil end
    if extra > 0 then
        strip.more.fs:SetText("+" .. extra); strip.more:ClearAllPoints(); strip.more:SetPoint("LEFT", strip, "LEFT", x, 0); strip.more:Show()
    else strip.more:Hide() end
    strip:SetShown(#list > 0)
end

local function BuildStrip()
    strip = CreateFrame("Frame", "LeelUI_MessengerStrip", UIParent)
    strip:SetFrameStrata("MEDIUM"); strip:SetSize(300, 40)
    strip.faces = {}
    strip.tip = CreateFrame("Frame", nil, strip); strip.tip:SetFrameStrata("TOOLTIP"); strip.tip:Hide()
    Box(strip.tip, 12, { 0.95, 0.70, 0.76 }, 0.85, "BACKGROUND", 0)
    local ti = ns.RoundRect(strip.tip, 11, { 0.10, 0.065, 0.07 }, "BACKGROUND", 1, 1); ti:SetColor({ 0.10, 0.065, 0.07 }, 0.97)
    strip.tip.fs = ns.Font(strip.tip, 11.5); strip.tip.fs:SetPoint("CENTER", 0, 0)
    strip.more = Pill(strip, "+0", 34, function() Open() end)
    strip.more.fs:SetTextColor(PK[1], PK[2], PK[3])
    local acc = 0
    strip:SetScript("OnUpdate", function(self, el)
        acc = acc + el
        if acc > 1 then acc = 0; Layout() end
        local now = GetTime()
        for _, b in ipairs(self.faces) do
            if b:IsShown() and b.key then
                local sc, gl = 1, 0
                local t0 = beatAt[b.key]
                if t0 then
                    sc, gl = BeatAt(now - t0)
                    if now - t0 >= BEATLEN then beatAt[b.key] = nil end
                end
                if b.hover then sc = sc * 1.15 end
                b.h:SetScale(math.max(0.05, b.base * sc))
                local px = b.sz
                b.glow:SetSize(px * 2.6, px * 2.6); b.glow:SetAlpha(gl * 0.9)
                if b.unread then
                    local f = (now % 1.6) / 1.6
                    b.pulse:SetSize(px * (1.15 + f * 1.1), px * (1.15 + f * 1.1)); b.pulse:SetAlpha(0.9 * (1 - f))
                end
            end
        end
    end)
    if ChatFrame1 then ChatFrame1:HookScript("OnSizeChanged", function() Layout() end) end
end

PaintPill = function()
    if not ns.db then return end
    if not strip then BuildStrip() end
    Layout()
end
ns.MsgrStripPaint = function() if strip or ns.db then PaintPill() end end

-- 새 귓말 → 그 얼굴이 맨 앞으로 + 하트 박동
Toast = function(key)
    if not DB().convs[key] then return end
    SDB().hidden[key] = nil
    beatAt[key] = GetTime()
    PaintPill()
end

----------------------------------------------------------------------
-- 채팅창에서 귓말 숨기기 (설정 · 메신저에만)
----------------------------------------------------------------------
local function Filter(_, event, ...)
    if On() and DB().only then return true end
    return false
end
do
    local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if add then
        for _, e in ipairs({ "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM" }) do pcall(add, e, Filter) end
    end
end

-- Shift + 클릭 템 = 메신저 입력칸에 링크
local function InsertLink(link)
    if F and F:IsShown() and F.input:HasFocus() and type(link) == "string" then F.input:Insert(link); return true end
end
if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", InsertLink) end
if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", InsertLink) end

----------------------------------------------------------------------
-- 이벤트
----------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LOGOUT", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER",
                     "CHAT_MSG_BN_WHISPER_INFORM", "PARTY_INVITE_REQUEST", "FRIENDLIST_UPDATE", "GUILD_ROSTER_UPDATE", "CHAT_MSG_SYSTEM" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, ...)
    if not ns.db then return end
    if e == "PLAYER_LOGIN" then
        local d = DB()
        -- 예전에 "성기사 기애란"처럼 직업이 붙어 저장된 대화는 이름만으로 고쳐요
        for k, cv in pairs(d.convs) do
            if not cv.bn and type(k) == "string" and k:find(" ", 1, true) then
                local nm, cls = CleanName(k)
                if nm and nm ~= k then
                    local old = d.convs[nm]
                    if old then for _, l in ipairs(cv.lines) do old.lines[#old.lines + 1] = l end; table.sort(old.lines, function(a, b) return (a.t or 0) < (b.t or 0) end)
                    else cv.name = nm; cv.cls = cv.cls or cls; d.convs[nm] = cv end
                    d.convs[k] = nil
                    if d.pins[k] then d.pins[nm] = true; d.pins[k] = nil end
                end
            end
        end
        C_Timer.After(2, function() if PaintPill then PaintPill() end end)
        return
    end
    if e == "PLAYER_LOGOUT" then
        local d = DB()
        if not d.log then wipe(d.convs) end
        for _, cv in pairs(d.convs) do
            -- 저장 파일에 비밀 값이 남지 않게
            for k = #cv.lines, 1, -1 do if Secret(cv.lines[k].x) then table.remove(cv.lines, k) end end
        end
        return
    end
    if e == "CHAT_MSG_SYSTEM" then
        -- "현재 OO라는 플레이어는 게임에 접속해 있지 않습니다." → 그 대화의 방금 보낸 말을 "안 보내짐"으로
        local msg = ...
        if type(msg) ~= "string" or Secret(msg) or not ERR_CHAT_PLAYER_NOT_FOUND_S then return end
        local pat = "^" .. ERR_CHAT_PLAYER_NOT_FOUND_S:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)") .. "$"
        local who = msg:match(pat)
        if not who then return end
        local key = KeyOfName(who)
        local cv = key and DB().convs[key]
        if not cv then return end
        for k = #cv.lines, math.max(1, #cv.lines - 5), -1 do
            local l = cv.lines[k]
            if l.me and not l.fail and Now() - (l.t or 0) < 10 then l.fail = true; break end
        end
        local last = cv.lines[#cv.lines]
        if not (last and last.sys and last.off) then Add(key, { sys = true, off = true, x = L("지금 접속해 있지 않아요") }) end
        if Visible() then Paint() end
        return
    end
    if e == "PARTY_INVITE_REQUEST" then
        local who = ...
        local key = KeyOfName(who)
        if key and DB().convs[key] then Add(key, { sys = true, x = (L("%s님이 파티에 초대했어요")):format(Short(key)) }); if Visible() then Paint() end end
        return
    end
    if e == "FRIENDLIST_UPDATE" or e == "GUILD_ROSTER_UPDATE" then
        guildAt = -100
        if Visible() then Paint() end
        return
    end
    pcall(OnWhisper, e, ...)
end)

SLASH_LEELMSGR1 = "/귓말"; SLASH_LEELMSGR2 = "/leelmsg"
SlashCmdList.LEELMSGR = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "시험" or msg == "test" then
        -- 가짜 귓말 2개 (창을 닫고 오게 해서 알림 · 알약도 보이게) · 답장은 실제로 보내지 않아요
        if F then F:Hide() end
        local key = "르엘토끼-시험"
        local cv = Conv(key, key); cv.cls = "PALADIN"; cv.test = true
        Add(key, { me = false, x = L("안녕하세요! 스트라솔름 같이 가실래요?") })
        Add(key, { me = true, x = L("좋아요 힐러 있어요?") })
        Add(key, { me = false, x = L("제가 힐이요 ㅎㅎ |cffa335ee|Hitem:13335::::::::60:::::::::|h[남작의 유언]|h|r 노려요") })
        cv.unread = (cv.unread or 0) + 1
        if Toast then Toast(key) end
        if PaintPill then PaintPill() end
        print(ns.L("|cfff2b3c2[르엘 귓말]|r 시험 귓말을 넣었어요. 채팅창 위 얼굴을 눌러 보세요. (시험 상대에겐 실제로 보내지 않아요)"))
        return
    end
    if F and F:IsShown() then F:Hide() else Open() end
end

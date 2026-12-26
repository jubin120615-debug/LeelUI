-- 르엘 퀘스트 판 (ForgLeveling 자리)
-- 다른 애드온(Questie) 없이 내 퀘스트 목록만 읽어서, 고른 퀘로 짧은 길을 짜고 따라가요.
--  * 고르기 판: 이 지역 · 다 한 퀘 · 다른 지역, 지도 위 번호 + 점선 길
--  * 따라가기 창: 지금 할 일 · 방향 화살표 · 거리 (르엘 UI 퀘스트 목록 "르엘 퀘스트 판" 자리)
--  * 위치 찾는 순서: 내가 잡던 곳 → 게임 지도 표시 → 길잡이 자료(퀘 준 사람 근처, 보고할 때)
-- /forg · /길잡이 · /퀘판

local ADDON, ns = ...
local D = ns.data or { brackets = {}, maps = {} }
local L = _G.LeelUI
-- 영어 (르엘 UI 언어 설정을 따라가요)
--  ns.T("글") = 화면에 쓸 글 · ns.T.Add / ns.T.Set / ns.T.Dbl = 툴팁 · ns.T.EN() = 영어인지
ns.T = setmetatable({}, { __call = function(_, s) if L and L.L then return L.L(s) end return s end })
function ns.T.EN() return L and L.EnOn and L.EnOn() or false end
function ns.T.Add(t, s, ...) return t:AddLine(ns.T(s), ...) end
function ns.T.Set(t, s, ...) return t:SetText(ns.T(s), ...) end
function ns.T.Dbl(t, a, b, ...) return t:AddDoubleLine(ns.T(a), ns.T(b), ...) end

local DB, CDB
local function Print(msg)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cfff2b3c2[Leel Quest]|r " .. ns.T(msg)) end
end

----------------------------------------------------------------------
-- 색 · 그리기 (르엘 UI가 있으면 그 부품을 씀)
----------------------------------------------------------------------
local P = (L and L.C) or {
    acc = { 0.949, 0.702, 0.761 }, accHi = { 1, 0.84, 0.878 }, tx = { 0.965, 0.925, 0.91 },
    tx2 = { 0.839, 0.627, 0.612 }, ink = { 0.227, 0.11, 0.141 }, plate = { 0.184, 0.145, 0.133, 0.88 },
    edge = { 0.839, 0.627, 0.612, 0.38 },
}
local MEDIA = (L and L.MEDIA) or "Interface\\AddOns\\LeelUI\\media\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local CHIP = { 0.173, 0.133, 0.125 }
local FLM_ICONS = "Interface\\AddOns\\ForgLeveling\\media\\"
local DIM = { 0.72, 0.64, 0.61 }
local COL = {
    easy = { { 0.184, 0.29, 0.173 }, { 0.75, 0.9, 0.706 } },
    mid  = { { 0.29, 0.247, 0.133 }, { 0.945, 0.851, 0.541 } },
    hard = { { 0.29, 0.141, 0.141 }, { 1, 0.69, 0.69 } },
    grey = { { 0.227, 0.18, 0.169 }, { 0.85, 0.8, 0.78 } },
    orange = { { 0.31, 0.19, 0.10 }, { 1, 0.74, 0.47 } },
    red  = { { 0.31, 0.11, 0.11 }, { 1, 0.55, 0.50 } },
    pink = { P.acc, P.ink },
    done = { { 0.945, 0.851, 0.541 }, P.ink },    -- 보고할 퀘 = 노랑 (따라가기 창 · 지도 번호와 같은 색)
}

local function Font(parent, size, color)
    if L and L.Font then return L.Font(parent, size, color) end
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(STANDARD_TEXT_FONT, size, "")
    fs:SetShadowColor(0, 0, 0, 0.85); fs:SetShadowOffset(1, -1)
    color = color or P.tx
    fs:SetTextColor(color[1], color[2], color[3])
    return fs
end
local function Num(parent, size, color)
    if L and L.Num then return L.Num(parent, size, color) end
    return Font(parent, size, color)
end
local function RR(parent, r, color, layer, sub, inset)
    if L and L.RoundRect then return L.RoundRect(parent, r, color, layer, sub, inset) end
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    t:SetTexture(WHITE); t:SetAllPoints()
    local o = { tex = { t } }
    function o:SetColor(c, a) t:SetVertexColor(c[1], c[2], c[3], a or c[4] or 1) end
    if color then o:SetColor(color) end
    return o
end
local function Plate(parent, r, fill, edge)
    if L and L.RoundPlate then return L.RoundPlate(parent, r, fill, edge) end
    local e = RR(parent, r, edge or P.edge, "BACKGROUND", 0)
    local f = RR(parent, r, fill or P.plate, "BACKGROUND", 1)
    return f, e
end
local function Button(parent, text, primary, fn, minW)
    if L and L.MakeButton then return L.MakeButton(parent, text, primary, fn, minW) end
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(math.max(minW or 0, 90), 24); b:SetText(text); b:SetScript("OnClick", fn)
    function b:SetLabel(t) self:SetText(t) end
    return b
end

-- 작은 색 알약 글씨
local function MakeChip(parent)
    local c = CreateFrame("Frame", nil, parent)
    c:SetHeight(18)
    c.bg = RR(c, 7, COL.grey[1], "BACKGROUND", 2, 0)
    c.fs = Font(c, 11, COL.grey[2]); c.fs:SetPoint("CENTER", 0, 0)
    function c:Set(text, kind)
        if not text then self:Hide() return end
        local k = COL[kind or "grey"] or COL.grey
        self.bg:SetColor(k[1]); self.fs:SetTextColor(k[2][1], k[2][2], k[2][3])
        self.fs:SetText(text)
        self.fs:ClearAllPoints()
        if self.icon and self.icon:IsShown() then
            -- 그림 + 숫자: 왼쪽 여백 3 · 그림 · 사이 3 · 숫자 · 오른쪽 여백 7
            self.fs:SetPoint("LEFT", self.icon, "RIGHT", 3, 0)
            self:SetWidth(3 + self.icon:GetWidth() + 3 + self.fs:GetStringWidth() + 7)
        else
            self.fs:SetPoint("CENTER", 0, 0)
            self:SetWidth(self.fs:GetStringWidth() + 14)
        end
        self:Show()
    end
    -- 숫자 앞 작은 그림 (! 할 일 · ? 반납)
    function c:SetIcon(path, coords)
        if not path then if self.icon then self.icon:Hide() end return end
        if not self.icon then
            self.icon = self:CreateTexture(nil, "ARTWORK")
            self.icon:SetSize(13, 13); self.icon:SetPoint("LEFT", 3, 0)
        end
        self.icon:SetTexture(path)
        if coords then self.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4]) else self.icon:SetTexCoord(0, 1, 0, 1) end
        self.icon:Show()
    end
    -- 색을 직접 정하는 알약 (직업 색 등)
    function c:SetRaw(text, bg, fg)
        self:Set(text, "grey")
        self.bg:SetColor(bg); self.fs:SetTextColor(fg[1], fg[2], fg[3])
    end
    return c
end

----------------------------------------------------------------------
-- 길잡이 자료 (forg.gg): 퀘 이름 → 준 사람 · 좌표 · 지역
----------------------------------------------------------------------
local function Norm(s)
    if not s then return "" end
    s = s:gsub("^%[[^%]]*%]%s*", "")
    s = s:gsub("%b()", "")
    s = s:gsub("[%s%p]", "")
    return s
end

local guide = {}       -- key → { zone, x, y, npc, level, order }
do
    local order = 0
    for _, b in ipairs(D.brackets or {}) do
        for _, z in ipairs(b.zones or {}) do
            for _, q in ipairs(z.quests or {}) do
                order = order + 1
                local k = Norm(q[2])
                if not guide[k] then
                    guide[k] = { zone = q[6] or z.name, x = q[4], y = q[5], npc = q[3], level = q[1], order = order }
                end
            end
        end
    end
end

----------------------------------------------------------------------
-- 지도 · 내 위치
----------------------------------------------------------------------
local function PlayerMap()
    if C_Map and C_Map.GetBestMapForUnit then
        local ok, m = pcall(C_Map.GetBestMapForUnit, "player")
        if ok then return m end
    end
end
local function PlayerXY(m)
    m = m or PlayerMap()
    if not (m and C_Map and C_Map.GetPlayerMapPosition) then return end
    local ok, p = pcall(C_Map.GetPlayerMapPosition, m, "player")
    if ok and p then
        local x, y = p:GetXY()
        if x and (x > 0 or y > 0) then return x * 100, y * 100 end
    end
end
local function ZoneText() return (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or "" end
local function MapName(m)
    if m and C_Map and C_Map.GetMapInfo then
        local ok, info = pcall(C_Map.GetMapInfo, m)
        if ok and info then return info.name end
    end
end
-- 이 지역 이름이 지금 지도인지
local function IsHere(zone, m)
    if not zone then return false end
    if D.maps and D.maps[zone] and m then return D.maps[zone] == m end
    return zone == ZoneText() or zone == MapName(m)
end

-- 지도 % 두 점 사이 거리(야드). 모르면 nil
local function Yards(m, ax, ay, bx, by)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local ok, _, a = pcall(C_Map.GetWorldPosFromMapPos, m, CreateVector2D(ax / 100, ay / 100))
    local ok2, _, b = pcall(C_Map.GetWorldPosFromMapPos, m, CreateVector2D(bx / 100, by / 100))
    if ok and ok2 and a and b then
        local dx, dy = b.x - a.x, b.y - a.y
        return math.sqrt(dx * dx + dy * dy), dx, dy
    end
end

----------------------------------------------------------------------
-- 내 퀘스트 목록 읽기
----------------------------------------------------------------------
local log, byId = {}, {}

local function ParseObjective(text, have, need, done)
    text = text or ""
    local name, a, b = text:match("^(.-)%s*:%s*(%d+)%s*/%s*(%d+)%s*$")
    if not name then a, b, name = text:match("^(%d+)%s*/%s*(%d+)%s+(.+)$") end
    if name and name ~= "" then text = name end
    have = have or tonumber(a); need = need or tonumber(b)
    if done == nil and have and need then done = have >= need end
    return { text = text, have = have, need = need, done = done and true or false }
end

local function Objectives(id, index)
    local out = {}
    if id and C_QuestLog and C_QuestLog.GetQuestObjectives then
        local ok, list = pcall(C_QuestLog.GetQuestObjectives, id)
        if ok and type(list) == "table" then
            for _, o in ipairs(list) do out[#out + 1] = ParseObjective(o.text, o.numFulfilled, o.numRequired, o.finished) end
        end
    end
    if #out == 0 and index and GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
        local ok, n = pcall(GetNumQuestLeaderBoards, index)
        for i = 1, (ok and n or 0) do
            local ok2, text, _, fin = pcall(GetQuestLogLeaderBoard, i, index)
            if ok2 and text then out[#out + 1] = ParseObjective(text, nil, nil, fin and true or nil) end
        end
    end
    return out
end

local function RewardXP(id)
    if not (id and GetQuestLogRewardXP) then return end
    local ok, xp = pcall(GetQuestLogRewardXP, id)
    if ok and type(xp) == "number" and xp > 0 then return xp end
end

local PinTooltip
do
-- 지도 핀 정보: 돈 · 보상 템 (퀘스트 로그에서 그 퀘를 잠깐 골라서 읽고 원래대로)
local rewardCache = {}
local function QuestRewards(e)
    if not e or not e.index then return end
    local key = (e.id or 0) .. ":" .. e.index
    local c = rewardCache[key]
    if c and GetTime() - c.t < 30 then return c end
    c = { t = GetTime(), money = 0, items = {}, choices = {} }
    local sel = GetQuestLogSelection and GetQuestLogSelection()
    pcall(function()
        if SelectQuestLogEntry then SelectQuestLogEntry(e.index) end
        if GetQuestLogRewardMoney then c.money = GetQuestLogRewardMoney() or 0 end
        for i = 1, (GetNumQuestLogRewards and GetNumQuestLogRewards() or 0) do
            local _, tex, n = GetQuestLogRewardInfo(i)
            if tex then c.items[#c.items + 1] = { tex = tex, n = n } end
        end
        for i = 1, (GetNumQuestLogChoices and GetNumQuestLogChoices() or 0) do
            local _, tex, n = GetQuestLogChoiceInfo(i)
            if tex then c.choices[#c.choices + 1] = { tex = tex, n = n } end
        end
    end)
    if sel and SelectQuestLogEntry then pcall(SelectQuestLogEntry, sel) end
    rewardCache[key] = c
    return c
end
local function LvText(lv)
    lv = tonumber(lv) or 0
    if lv <= 0 then return "" end
    local col = GetQuestDifficultyColor and GetQuestDifficultyColor(lv)
    local hex = col and ("|cff%02x%02x%02x"):format(col.r * 255, col.g * 255, col.b * 255) or "|cffffffff"
    return hex .. "Lv " .. lv .. "|r"
end
local function Comma(n) return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end
local TAGTXT = { elite = "|cffffb15c정예|r", dungeon = "|cffc8b0ff던전|r", raid = "|cffff7a7a공격대|r" }
PinTooltip = function(gg)
    local multi = #gg.ns > 1
    ns.T.Set(GameTooltip, multi and ("이 자리 퀘 " .. #gg.ns .. "개") or "Leel Quest", 1, 0.84, 0.88)
    local sumXP, sumMoney = 0, 0
    for i, num in ipairs(gg.ns) do
        local e = gg.es[i]
        if e then
            local right = LvText(e.level) .. (e.tag and TAGTXT[e.tag] and ("  " .. TAGTXT[e.tag]) or "")
            ns.T.Dbl(GameTooltip, ("|cfff2b3c2%d|r  %s"):format(num, e.title or "?"), right, 1, 1, 1, 1, 1, 1)
            -- 진행: 반납 / 목표 (두 줄까지)
            if e.done then
                ns.T.Add(GameTooltip, "   |cffffd34d반납하러 가요|r")
            else
                for k, o in ipairs(e.objs or {}) do
                    if k > 2 then break end
                    local prog = (o.have and o.need) and (" " .. o.have .. "/" .. o.need) or ""
                    local col = o.done and "|cff7fd67a" or "|cffcbbab5"
                    ns.T.Add(GameTooltip, "   " .. col .. (o.text or "") .. prog .. "|r")
                end
            end
            local rw = QuestRewards(e)
            local money = rw and rw.money or 0
            local xpTxt = e.xp and ("경험치 |cffffd6e0+" .. Comma(e.xp) .. "|r") or "경험치 |cff9a8a86?|r"
            local moneyTxt = (money > 0 and GetCoinTextureString) and GetCoinTextureString(money) or ""
            ns.T.Dbl(GameTooltip, "   " .. xpTxt, moneyTxt, 0.95, 0.88, 0.86, 1, 1, 1)
            if rw and (#rw.items > 0 or #rw.choices > 0) then
                local s = "   "
                for _, it in ipairs(rw.items) do s = s .. "|T" .. it.tex .. ":20:20:0:0|t " end
                if #rw.choices > 0 then
                    if #rw.items > 0 then s = s .. " |cff9a8a86+|r " end
                    for _, it in ipairs(rw.choices) do s = s .. "|T" .. it.tex .. ":20:20:0:0|t " end
                    s = s .. " |cff9a8a86중 1개 고르기|r"
                end
                ns.T.Add(GameTooltip, s)
            end
            sumXP = sumXP + (e.xp or 0); sumMoney = sumMoney + money
            if multi and i < #gg.ns then ns.T.Add(GameTooltip, " ") end
        end
    end
    if multi and sumXP > 0 then
        ns.T.Dbl(GameTooltip, "모두 하면 |cffffd6e0+" .. Comma(sumXP) .. "|r", (sumMoney > 0 and GetCoinTextureString) and GetCoinTextureString(sumMoney) or "", 1, 0.84, 0.88, 1, 1, 1)
    end
end
end

-- 정예 · 던전 · 공격대 퀘 알아내기 (Questie가 고친 값 → 게임 값)
local TAG_KIND = { [1] = "elite", [81] = "dungeon", [62] = "raid", [88] = "raid", [89] = "raid", [85] = "dungeon" }
local TAG_NAME = { elite = "정예", dungeon = "던전", raid = "공격대" }
local tagCache, tagMiss = {}, {}
local function KindFromName(n)
    if type(n) ~= "string" or n == "" then return end
    if n:find("던전") or n:find("Dungeon") or n:find("영웅") or n:find("Heroic") then return "dungeon" end
    if n:find("공격대") or n:find("Raid") then return "raid" end
    if n:find("정예") or n:find("Elite") or n:find("파티") or n:find("Group") then return "elite" end
end
-- 게임 퀘스트 일지에 보이는 표시(던전 · 정예 · 공격대)를 먼저 믿고, 없으면 Questie 자료로
local function QuestTag(id, logTag)
    if not id then return KindFromName(logTag) end
    if tagCache[id] then return tagCache[id] end
    local kind = KindFromName(logTag)
    if kind then tagCache[id] = kind; return kind end
    tagMiss = tagMiss or {}
    if tagMiss[id] and GetTime() - tagMiss[id] < 20 then return end   -- 못 찾은 퀘는 20초에 한 번만 다시
    local answered = false
    if not kind and C_QuestLog and C_QuestLog.GetQuestTagInfo then
        local ok, info = pcall(C_QuestLog.GetQuestTagInfo, id)
        if ok and type(info) == "table" then
            answered = true
            kind = TAG_KIND[info.tagID] or KindFromName(info.tagName)
        end
    end
    if not kind and GetQuestTagInfo then
        local ok, a, b = pcall(GetQuestTagInfo, id)
        if ok and (a or b) then
            answered = true
            kind = TAG_KIND[a] or KindFromName(b)
        end
    end
    if not kind then
        local QL = _G.QuestieLoader
        if QL and QL.ImportModule then
            local ok, QDB = pcall(QL.ImportModule, QL, "QuestieDB")
            if ok and type(QDB) == "table" and QDB.GetQuestTagInfo then
                local ok2, a, b = pcall(QDB.GetQuestTagInfo, id)
                if ok2 and (a or b) then kind = TAG_KIND[a] or KindFromName(b) end
            end
        end
    end
    if kind then tagCache[id] = kind else tagMiss[id] = GetTime() end   -- 찾았을 때만 기억
    return kind
end

local function ReadLog()
    local list, header = {}, nil
    local n = GetNumQuestLogEntries and GetNumQuestLogEntries() or 0
    if type(n) ~= "number" then n = 0 end
    local function Title(i)
        if GetQuestLogTitle then return GetQuestLogTitle(i) end
        local info = C_QuestLog and C_QuestLog.GetInfo and C_QuestLog.GetInfo(i)
        if not info then return end
        local comp = info.questID and C_QuestLog.IsComplete and C_QuestLog.IsComplete(info.questID)
        return info.title, info.level, info.suggestedGroup, info.isHeader, nil, comp and 1 or nil, nil, info.questID
    end
    if n == 0 and not GetNumQuestLogEntries and C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
        n = C_QuestLog.GetNumQuestLogEntries() or 0
    end
    -- 시간 제한 퀘: 게임 퀘스트 창의 "남은 시간" (끝나는 때를 GetTime 기준으로 기억 · 화면에선 1초마다 다시 셈)
    local timerAt = {}
    if GetQuestTimers and GetQuestIndexForTimer then
        local ok, t = pcall(function() return { GetQuestTimers() } end)
        if ok and t then
            for ti, left in ipairs(t) do
                local okI, qi = pcall(GetQuestIndexForTimer, ti)
                if okI and type(qi) == "number" and type(left) == "number" then timerAt[qi] = GetTime() + left end
            end
        end
    end
    for i = 1, n do
        local title, level, group, isHeader, _, isComplete, _, id = Title(i)
        if title then
            if isHeader then
                header = title
            else
                local objs = Objectives(id, i)
                local done = (isComplete == 1 or isComplete == true)
                if not done and id and C_QuestLog and C_QuestLog.IsComplete then
                    local ok, r = pcall(C_QuestLog.IsComplete, id); if ok and r then done = true end
                end
                if not done and #objs > 0 then
                    done = true
                    for _, o in ipairs(objs) do if not o.done then done = false break end end
                end
                local failed = isComplete == -1
                list[#list + 1] = {
                    id = id, title = title, key = Norm(title), level = level or 0, group = tonumber(group) or 0, tag = QuestTag(id, type(group) == "string" and group or nil),
                    zone = header, done = done and not failed, failed = failed, objs = objs, xp = RewardXP(id), index = i,
                    timeExp = timerAt[i],
                }
                local le = list[#list]
                if not le.timeExp and id and C_QuestLog and C_QuestLog.GetTimeAllowed then
                    local okT, total, elapsed = pcall(C_QuestLog.GetTimeAllowed, id)
                    if okT and type(total) == "number" and type(elapsed) == "number" and total > 0 and total > elapsed then
                        le.timeExp = GetTime() + (total - elapsed)
                    end
                end
            end
        end
    end
    log, byId = list, {}
    for _, e in ipairs(list) do if e.id then byId[e.id] = e end end
end
-- "남은 시간 56분 38초" (게임 퀘스트 창과 같은 말) · 끝났으면 nil
ns.LQTimeLeftText = function(exp)
    if not exp then return nil end
    local left = math.floor(exp - GetTime())
    if left <= 0 then return "|cffff6b6b" .. ns.T("시간 끝") .. "|r" end
    local h, m, sec = math.floor(left / 3600), math.floor(left % 3600 / 60), left % 60
    local t
    if h > 0 then t = ns.T("%d시간 %d분"):format(h, m)
    elseif m > 0 then t = ns.T("%d분 %d초"):format(m, sec)
    else t = ns.T("%d초"):format(sec) end
    return (left < 300 and "|cffff6b6b" or "|cffffc27a") .. ns.T("남은 시간") .. " " .. t .. "|r"
end

-- 목표 숫자가 오를 때 서 있던 곳 기억 (예전 길잡이 기록과 같은 모양: 이름 기준)
local lastSum = {}
-- 목표 이름만 (숫자 6/15 같은 진행 수는 빼고)
local function ObjKey(t)
    t = tostring(t or ""):gsub("%d+%s*/%s*%d+", ""):gsub("%d+%%", "")
    return Norm(t)
end
local function Learn()
    if not DB then return end
    DB.learned = DB.learned or {}
    local m = PlayerMap()
    local px, py = PlayerXY(m)
    -- 목표마다 따로 기억해요: 목표 1을 하던 곳이 목표 2 자리로 남지 않게
    for _, e in ipairs(log) do
        local prevT = lastSum[e.key]
        local nowT = {}
        for i, o in ipairs(e.objs) do nowT[i] = o.have or (o.done and 1 or 0) end
        if type(prevT) == "table" and px then
            for i, o in ipairs(e.objs) do
                if prevT[i] and nowT[i] > prevT[i] then
                    local okey = e.key .. "#" .. ObjKey(o.text or tostring(i))
                    local Lr = DB.learned[okey]
                    if Lr and Lr.map == m and Lr.n then
                        local k = math.min(Lr.n, 9)
                        Lr.x = (Lr.x * k + px) / (k + 1); Lr.y = (Lr.y * k + py) / (k + 1); Lr.n = Lr.n + 1
                    else
                        DB.learned[okey] = { zone = ZoneText(), x = px, y = py, n = 1, map = m }
                    end
                end
            end
        end
        lastSum[e.key] = nowT
    end
end

----------------------------------------------------------------------
-- 위치 찾기 (지금 지도 기준, 지도 %)
----------------------------------------------------------------------
local SRC = { questie = "Questie", learned = "내가 잡던 곳", game = "게임 지도 표시", guide = "길잡이 자료", none = "위치 모름" }
local SRC_ICON = { questie = "|cfff1d98a●|r ", learned = "|cffffd6e0●|r ", game = "|cffb4d2f2●|r ", guide = "|cfff2b3c2●|r ", none = "|cff8a7a76●|r " }

-- Questie가 켜져 있으면: 그 퀘스트의 지도 아이콘(목표 · 반납 NPC) 중 내 위치에서 가장 가까운 곳
local qieCache = {}
-- 다른 지도(옆 지역)의 좌표를 지금 지도 좌표로 바꿔요 (지금 지도 밖이면 0~100 밖 값이 나와요)
local function ToMap(src, x, y, m)
    if src == m then return x, y end
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local ok, c1, w = pcall(C_Map.GetWorldPosFromMapPos, src, CreateVector2D(x / 100, y / 100))
    local ok0, c0, w00 = pcall(C_Map.GetWorldPosFromMapPos, m, CreateVector2D(0, 0))
    local ok1, _, w11 = pcall(C_Map.GetWorldPosFromMapPos, m, CreateVector2D(1, 1))
    if not (ok and ok0 and ok1 and w and w00 and w11) or c1 ~= c0 then return end
    local dy, dx = w11.y - w00.y, w11.x - w00.x
    if math.abs(dy) < 1e-6 or math.abs(dx) < 1e-6 then return end
    return (w.y - w00.y) / dy * 100, (w.x - w00.x) / dx * 100
end

local function QuestiePos(e, m, px, py)
    if not (e.id and m and _G.QuestieLoader and _G.QuestieLoader.ImportModule) then return end
    local now = GetTime()
    local c = qieCache[e.id]
    if not c or now - c.t > 4 then
        c = { t = now, obj = {}, fin = {} }
        qieCache[e.id] = c
        local ok, QM = pcall(_G.QuestieLoader.ImportModule, _G.QuestieLoader, "QuestieMap")
        local frames = ok and type(QM) == "table" and type(QM.questIdFrames) == "table" and QM.questIdFrames[e.id]
        if type(frames) == "table" then
            for _, fname in pairs(frames) do
                local fr = type(fname) == "string" and _G[fname] or fname
                local d = type(fr) == "table" and fr.data
                -- 다른 퀘에 다시 쓰인 아이콘 틀은 건너뛰어요
                local qid = type(d) == "table" and (d.Id or (type(d.QuestData) == "table" and d.QuestData.Id))
                if type(d) == "table" and fr.x and fr.y and fr.UiMapID and #c.obj < 300 and (not qid or qid == e.id) then
                    local od = type(d.ObjectiveData) == "table" and d.ObjectiveData or nil
                    local pt = { map = fr.UiMapID, x = fr.x, y = fr.y, idx = d.ObjectiveIndex, npc = d.Name,
                                 qdone = od and od.Completed or nil, desc = od and od.Description or nil }
                    if d.Type == "complete" then c.fin[#c.fin + 1] = pt
                    elseif d.ObjectiveIndex then c.obj[#c.obj + 1] = pt end
                end
            end
        end
    end
    -- 완료 퀘: 반납 NPC (보통 한 곳) → 가장 가까운 것
    if e.done then
        -- Questie 아이콘이 없으면 (꺼 뒀거나 아직 안 그림) Questie 자료에 바로 물어봐요
        if #c.fin == 0 and not c.finAsked then
            c.finAsked = true
            pcall(function()
                local QL = _G.QuestieLoader
                local QDB, ZDB = QL:ImportModule("QuestieDB"), QL:ImportModule("ZoneDB")
                local fb = QDB.QueryQuestSingle(e.id, "finishedBy")
                for _, npc in ipairs(fb and fb[1] or {}) do
                    local nm = QDB.QueryNPCSingle(npc, "name")
                    for area, pts in pairs(QDB.QueryNPCSingle(npc, "spawns") or {}) do
                        local mp = ZDB:GetUiMapIdByAreaId(area)
                        for _, pt in ipairs(mp and pts or {}) do
                            if pt[1] and pt[1] > 0 and #c.fin < 40 then c.fin[#c.fin + 1] = { map = mp, x = pt[1], y = pt[2], npc = nm } end
                        end
                    end
                end
            end)
        end
        local best, bd
        for _, p in ipairs(c.fin) do
            if p.map == m then
                local d = px and ((p.x - px) ^ 2 + (p.y - py) ^ 2) or 0
                if not bd or d < bd then best, bd = p, d end
            end
        end
        if best then return best.x, best.y end
        -- 반납 NPC가 옆 지역에 있으면 그쪽을 가리켜요
        for _, p in ipairs(c.fin) do
            local x, y = ToMap(p.map, p.x, p.y, m)
            if x then return x, y end
        end
        return
    end
    -- 하는 중인 퀘: 남은 목표의 몹/물건이 가장 많이 몰린 곳의 가운데 (내 위치와 상관없이 늘 같은 자리)
    local key = m .. ":" .. (function()
        local t = {}
        for i, o in ipairs(e.objs) do t[#t + 1] = o.done and "1" or "0" end
        return table.concat(t)
    end)()
    if c.centerKey == key and c.center ~= nil then
        if c.center then return c.center[1], c.center[2] end
        return
    end
    -- 이 아이콘의 목표가 끝났나: Questie가 아는 완료 → 목표 글자로 맞춰 본 게임 값 → 번호로 맞춘 게임 값
    --   (Questie의 목표 번호가 게임 순서와 다를 때가 있어서 번호는 마지막에)
    local function ObjDone(p)
        if p.qdone ~= nil then return p.qdone and true or false end
        if type(p.desc) == "string" and p.desc ~= "" then
            local want = Norm(p.desc)
            for _, o in ipairs(e.objs) do
                local t = Norm(o.text or "")
                if t ~= "" and (t == want or t:find(want, 1, true) or want:find(t, 1, true)) then return o.done end
            end
        end
        local o = p.idx and e.objs[p.idx]
        return o and o.done or false
    end
    local here, other = {}, {}
    for _, p in ipairs(c.obj) do
        if not ObjDone(p) then
            if p.map == m then here[#here + 1] = p
            else other[p.map] = other[p.map] or {}; table.insert(other[p.map], p) end
        end
    end
    c.centerKey = key
    -- 몹/물건이 가장 많이 몰린 곳의 가운데
    local function Center(pts)
        local R2 = 6 * 6          -- 지도 % 기준 반경 6
        local bestI, bestN = 1, -1
        for i, a in ipairs(pts) do
            local n = 0
            for _, b in ipairs(pts) do
                if (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 <= R2 then n = n + 1 end
            end
            if n > bestN then bestI, bestN = i, n end
        end
        local a, sx, sy, n = pts[bestI], 0, 0, 0
        for _, b in ipairs(pts) do
            if (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 <= R2 then sx, sy, n = sx + b.x, sy + b.y, n + 1 end
        end
        return sx / n, sy / n
    end
    if #here > 0 then
        local x, y = Center(here)
        c.center = { x, y }
        return x, y
    end
    -- 이 지도엔 남은 목표가 없어요 → 남은 목표가 있는 옆 지역(가장 많은 곳)을 이 지도 좌표로 바꿔서 가리켜요
    local bestMap, bestN = nil, 0
    for mp, list in pairs(other) do if #list > bestN then bestMap, bestN = mp, #list end end
    if bestMap then
        local ox, oy = Center(other[bestMap])
        local x, y = ToMap(bestMap, ox, oy, m)
        if x then c.center = { x, y }; return x, y end
    end
    c.center = false
end

-- 완료한 퀘의 반납 NPC (Questie): { map, x, y, npc } 하나 (지금 지도에 있으면 그것, 아니면 첫 번째)
-- Questie 자료에 한글 이름이 없는 NPC(영어로 나옴)는, 그 NPC에게 반납 창을 한 번 열면 한글 이름을 배워 둬요
local function NpcKo(name)
    if type(name) ~= "string" then return name end
    if ns.T.EN() then return name end
    local ko = DB and DB.npcKo and DB.npcKo[name]
    return ko or name
end
local function TurnInInfo(e)
    if not (e.done and e.id) then return end
    QuestiePos(e, PlayerMap(), nil, nil)        -- 캐시 채우기
    local c = qieCache[e.id]
    if not (c and #c.fin > 0) then return end
    local m = PlayerMap()
    for _, p in ipairs(c.fin) do if p.map == m then return p end end
    return c.fin[1]
end

-- 반납 NPC 이름 (모르면 nil)
local function TurnNpc(e)
    if not (e and e.done) then return end
    local t = TurnInInfo(e)
    local g = guide[e.key]
    return NpcKo((t and t.npc) or (g and g.npc)) or nil
end

-- 완료한 퀘는 반납 NPC가 있는 지역으로, 하는 중인 퀘는 퀘스트 일지 지역으로
local mapNameCache = {}
-- 퀘 목록 묶음 이름이 지역이 아닐 때 (직업 퀘 "주술사" 등): 목표가 있는 실제 지역 이름으로
local classHeader
local function IsClassHeader(h)
    if not h then return false end
    if not classHeader then
        classHeader = {}
        for _, t in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
            for _, n in pairs(t) do classHeader[n] = true end
        end
        local n = UnitClass("player"); if n then classHeader[n] = true end
    end
    return classHeader[h] or false
end
-- 게임(블리자드)이 아는 퀘 지역 지도 번호
local function GameQuestMap(id)
    if not id then return end
    local f = _G.GetQuestUiMapID
    if f then
        local ok, mm = pcall(f, id)
        if ok and type(mm) == "number" and mm > 0 then return mm end
    end
end
local objZoneCache = {}
local function ObjZone(e)
    if not e.id then return end
    local hit = objZoneCache[e.id]
    if hit and GetTime() - hit.t < 10 then return hit.z end
    local z
    local gm = GameQuestMap(e.id)              -- 게임이 아는 지역 먼저
    if gm then z = MapName(gm) end
    if z then objZoneCache[e.id] = { t = GetTime(), z = z }; return z end
    pcall(QuestiePos, e, PlayerMap(), nil, nil)   -- Questie 목표 자리 읽어 두기
    local c = qieCache[e.id]
    if c then
        for _, p in ipairs(c.obj or {}) do
            if p.map and not p.qdone then z = MapName(p.map); if z then break end end
        end
        if not z then for _, p in ipairs(c.obj or {}) do if p.map then z = MapName(p.map); if z then break end end end end
    end
    objZoneCache[e.id] = { t = GetTime(), z = z }
    return z
end

local function ZoneKey(e)
    if e.done then
        local t = TurnInInfo(e)
        if t and t.map then
            local n = mapNameCache[t.map]
            if n == nil then n = MapName(t.map) or false; mapNameCache[t.map] = n end
            if n then return n end
        end
    end
    if IsClassHeader(e.zone) then
        local z = ObjZone(e)
        if z then return z end
    end
    return e.zone or "기타"
end

-- 비행 지도 도우미(TaxiHelp)용: 퀘마다 갈 지역 · 자리
--   완료 = 반납 NPC 지역 (Leel Quest 묶음과 같음) · 하는 중 = 목표 지역
--   { title, done, zone, map, x, y (0~100), npc }
function ns.LQSpots()
    if not log or #log == 0 then pcall(ReadLog) end
    local out = {}
    for _, e in ipairs(log or {}) do
        local z = ZoneKey(e)
        local sp = { title = e.title, done = e.done and true or false, zone = z, id = e.id }
        if e.done then
            local t = TurnInInfo(e)
            if t then sp.map, sp.x, sp.y, sp.npc = t.map, t.x, t.y, NpcKo(t.npc) end
        else
            pcall(QuestiePos, e, PlayerMap(), nil, nil)
            local c = e.id and qieCache[e.id]
            if c then for _, p in ipairs(c.obj or {}) do if p.map and not p.qdone then sp.map, sp.x, sp.y = p.map, p.x, p.y; break end end end
        end
        out[#out + 1] = sp
    end
    return out
end
_G.LeelQuestSpots = function() local ok, r = pcall(ns.LQSpots); return ok and r or nil end

local function GamePos(id, m)
    if not (id and m) then return end
    local function On(map)
        if not (C_QuestLog and C_QuestLog.GetQuestsOnMap) then return end
        local ok, list = pcall(C_QuestLog.GetQuestsOnMap, map)
        if ok and type(list) == "table" then
            for _, info in ipairs(list) do
                if info.questID == id and info.x and (info.x > 0 or info.y > 0) then return info.x * 100, info.y * 100 end
            end
        end
    end
    local x, y = On(m)
    if x then return x, y end
    -- 게임이 아는 퀘 지역이 다른 곳이면: 그 지역 표시를 지금 지도로 옮겨 보고, 안 되면 "다른 곳"이라고 알려요
    local qm = GameQuestMap(id)
    if qm and qm ~= m then
        local qx, qy = On(qm)
        if qx then
            local tx, ty = ToMap(qm, qx, qy, m)
            if tx and tx >= -50 and tx <= 150 and ty >= -50 and ty <= 150 then return tx, ty end
        end
        return nil, nil, qm
    end
end
-- 게임이 알려주는 "다음 갈 곳" (다른 지역 · 다른 대륙으로 가는 길목 포함)
local function GameWaypoint(id, m)
    if not (id and m) then return end
    if C_QuestLog and C_QuestLog.GetNextWaypoint then
        local ok, wm, wx, wy = pcall(C_QuestLog.GetNextWaypoint, id)
        if ok and wm and wx and (wx > 0 or wy > 0) then
            if wm == m then return wx * 100, wy * 100 end
            local x, y = ToMap(wm, wx * 100, wy * 100, m)
            if x and x >= -50 and x <= 150 and y >= -50 and y <= 150 then return x, y end
        end
    end
end
-- 게임이 알려주는 다음 길 안내 글 (예: "타렌 밀농장으로 가세요")
local function GameWaypointText(id)
    if id and C_QuestLog and C_QuestLog.GetNextWaypointText then
        local ok, t = pcall(C_QuestLog.GetNextWaypointText, id)
        if ok and type(t) == "string" and t ~= "" then return t end
    end
end

local function QuestPos(e, m)
    local g = guide[e.key]
    -- 1) 게임(블리자드)이 지도에 알려주는 퀘 자리
    do
        local x, y, away = GamePos(e.id, m)
        if x and e.done then
            -- 반납: 게임 표시가 반납 NPC 자리와 동떨어진 퀘가 있어요 (예: 나피엔과 대화하기 = 북쪽 끝인데 자에데나르 남서쪽)
            --   → 이 지도에 있는 반납 NPC를 Questie 가 알고, 게임 표시가 그 누구와도 가깝지 않으면 NPC 자리로
            local px, py = PlayerXY(m)
            local qx, qy = QuestiePos(e, m, px, py)
            local c, known, near = qieCache[e.id], false, false
            for _, p in ipairs(c and c.fin or {}) do
                if p.map == m then
                    known = true
                    if (p.x - x) ^ 2 + (p.y - y) ^ 2 <= 16 then near = true break end
                end
            end
            if known and not near and qx then return qx, qy, "questie" end
        end
        if x then return x, y, "game" end
        -- 게임이 "다른 지역(대륙)"이라고 알면 Questie · 잡던 곳은 안 써요 (엉뚱한 자리 방지): 길목만
        if away and not e.done then
            local wx, wy = GameWaypoint(e.id, m)
            if wx then return wx, wy, "game" end
            return nil, nil, "none"
        end
    end
    -- 2) Questie 자료
    do
        local px, py = PlayerXY(m)
        local qx, qy = QuestiePos(e, m, px, py)
        if qx then return qx, qy, "questie" end
    end
    -- 3) 게임이 알려주는 다음 갈 곳 (목표가 다른 지역 · 대륙에 있을 때 길목)
    do local x, y = GameWaypoint(e.id, m); if x then return x, y, "game" end end
    if e.done then
        -- 길잡이 자료의 좌표는 "준 사람" 자리예요. Questie가 반납 NPC를 알면 (다른 지역 · 대륙이어도)
        -- 준 사람 자리를 반납 자리로 쓰지 않아요 (예: 스톨리의 빚 = 무법항에서 받고 타나리스 스톨리에게 반납)
        local c = qieCache[e.id]
        if c and c.fin and #c.fin > 0 then return nil, nil, "none" end
        if g and g.x and IsHere(g.zone, m) then return g.x, g.y, "guide" end
        return nil, nil, "none"
    end
    -- 4) 잡던 곳: 아직 안 끝난 목표를 하던 자리만 (끝난 목표 자리는 안 써요)
    if DB and DB.learned then
        for i, o in ipairs(e.objs) do
            if not o.done then
                local Lr = DB.learned[e.key .. "#" .. ObjKey(o.text or tostring(i))]
                if Lr and Lr.x and (Lr.map == m or (not Lr.map and Lr.zone == ZoneText())) then return Lr.x, Lr.y, "learned" end
            end
        end
        -- 예전 방식(퀘 하나에 한 자리)은 목표가 하나뿐인 퀘에만
        local Lr = DB.learned[e.key]
        if Lr and Lr.x and #e.objs <= 1 and (Lr.map == m or (not Lr.map and Lr.zone == ZoneText())) then return Lr.x, Lr.y, "learned" end
    end
    return nil, nil, "none"
end

local function OnMap(x, y) return x and y and x >= 0 and x <= 100 and y >= 0 and y <= 100 end
local function InZone(e, m)
    if e.zone and (e.zone == ZoneText() or e.zone == MapName(m)) then return true end
    local x, y = QuestPos(e, m)
    return x ~= nil and x >= 0 and x <= 100 and y >= 0 and y <= 100   -- 옆 지역을 가리키는 값은 "여기"가 아니에요
end

-- 난이도: 글씨는 퀘 레벨, 색이 난이도 (빨강 어려움 · 노랑 보통 · 초록 쉬움 · 회색 너무 쉬움)
-- 와우 포에버는 퀘 레벨이 조금만 높아도 힘들어서: 내 레벨보다 3 이상 = 어려움, 1~2 = 보통
-- 직업 퀘: Questie 자료에 "이 직업만"이 있으면 그 직업 (보통 내 직업)
local classCache = {}
local function ClassQuest(id)
    id = tonumber(id)
    if not id then return end
    if classCache[id] ~= nil then return classCache[id] or nil end
    local QL = _G.QuestieLoader
    local mask
    if QL and QL.ImportModule then
        local ok, QDB = pcall(QL.ImportModule, QL, "QuestieDB")
        if ok and type(QDB) == "table" and type(QDB.QueryQuestSingle) == "function" then
            local ok2, r = pcall(QDB.QueryQuestSingle, id, "requiredClasses")
            if not (ok2 and r) then ok2, r = pcall(QDB.QueryQuestSingle, QDB, id, "requiredClasses") end
            if ok2 and type(r) == "number" then mask = r end
        end
    end
    if not mask then return end          -- Questie가 아직 준비 안 됨: 다음에 다시
    local FULL = 0
    for i = 1, 12 do FULL = FULL + 2 ^ (i - 1) end
    if mask == 0 or mask >= FULL then classCache[id] = false return end
    local name, file, cid = UnitClass("player")
    local mine = cid and (math.floor(mask / 2 ^ (cid - 1)) % 2 == 1)
    if not mine then
        for i = 1, 12 do
            if math.floor(mask / 2 ^ (i - 1)) % 2 == 1 and GetClassInfo then
                local n, f = GetClassInfo(i)
                if n then name, file = n, f break end
            end
        end
    end
    if not file then classCache[id] = false return end
    classCache[id] = { name = name, file = file }
    return classCache[id]
end

-- 레벨 색: 게임 퀘스트 목록과 똑같이 (빨강 · 주황 · 노랑 · 초록 · 회색)
local REL = { [0] = "grey", [1] = "easy", [2] = "mid", [3] = "orange", [4] = "red" }
local function GameColor(lv, qid)
    -- 게임 퀘스트 목록이 쓰는 방법 그대로: 퀘스트 번호로 "나에게 얼마나 어려운지"를 물어봐요
    if qid and C_PlayerInfo and C_PlayerInfo.GetContentDifficultyQuestForPlayer then
        local ok, rel = pcall(C_PlayerInfo.GetContentDifficultyQuestForPlayer, qid)
        if ok and rel ~= nil and REL[rel] then return REL[rel] end
    end
    if lv <= 0 then return "grey" end
    local me = UnitLevel("player") or 1
    if GetQuestDifficultyColor and QuestDifficultyColors then
        local ok, c = pcall(GetQuestDifficultyColor, lv)
        local Q = QuestDifficultyColors
        -- 표가 복사돼서 올 수도 있어서, 같은 표인지가 아니라 색 값으로 맞춰 봐요
        local function Same(x)
            return x and c and math.abs((x.r or 0) - (c.r or -1)) < 0.02 and math.abs((x.g or 0) - (c.g or -1)) < 0.02
                and math.abs((x.b or 0) - (c.b or -1)) < 0.02
        end
        if ok and type(c) == "table" then
            if Same(Q.impossible) then return "red"
            elseif Same(Q.verydifficult) then return "orange"
            elseif Same(Q.difficult) then return "mid"
            elseif Same(Q.standard) then return "easy"
            elseif Same(Q.trivial) or Same(Q.header) then return "grey" end
            -- 이름표에 없는 색이면 색 자체로 가늠
            local r, g, b = c.r or 1, c.g or 1, c.b or 1
            if r > 0.9 and g < 0.3 then return "red"
            elseif r > 0.9 and g < 0.65 then return "orange"
            elseif r > 0.9 and g > 0.75 and b < 0.3 then return "mid"
            elseif g > 0.6 and r < 0.5 then return "easy"
            else return "grey" end
        end
    end
    local d = lv - me
    if d >= 5 then return "red" elseif d >= 3 then return "orange" elseif d >= -2 then return "mid" end
    local greyAt = me - ((GetQuestGreenRange and GetQuestGreenRange()) or 7) - 1
    if lv <= greyAt then return "grey" end
    return "easy"
end

-- 난이도: 글씨는 퀘 레벨, 색은 게임과 같은 난이도 색.
-- 둘째 값(쉬움만 거르기 · 어려움 빼기용)은 그대로: 와우 포에버는 퀘 레벨이 조금만 높아도 힘들어서 +3 이상 = 어려움, +1~2 = 보통
local function Diff(e)
    local lv = e.level or 0
    local me = UnitLevel("player") or 1
    local d = lv - me
    local txt = lv > 0 and ("Lv " .. lv) or "Lv ?"
    -- 정예 · 던전 · 파티 퀘: 보통은 빨강, 내 레벨에 회색(경험치 적음)이면 회색
    if e.tag or (e.group and e.group > 1) then
        local t2 = txt .. " · " .. (e.tag and (TAG_NAME[e.tag] or "정예") or "파티")
        if lv > 0 and GameColor(lv, tonumber(e.id)) == "grey" then return t2, "hard", "grey" end
        return t2, "hard", "red"
    end
    local col = GameColor(lv, tonumber(e.id))
    if d >= 3 then return txt, "hard", col end
    if d >= 1 then return txt, "mid", col end
    return txt, "easy", col
end

local function Progress(e)
    if e.done then
        local t = TurnInInfo(e)
        local g = guide[e.key]
        local npc = NpcKo((t and t.npc) or (g and g.npc))
        return "완료 · " .. (npc and ("반납: " .. npc) or "반납하러 가기")
    end
    for _, o in ipairs(e.objs) do
        if not o.done then
            if o.have and o.need then return ("%s %d/%d"):format(o.text, o.have, o.need) end
            return o.text
        end
    end
    return ""
end

----------------------------------------------------------------------
-- 길 짜기: 내 위치에서 가장 가까운 것부터 차례로 (위치 모르는 건 맨 뒤)
----------------------------------------------------------------------
local function Sel() CDB.sel = CDB.sel or {}; return CDB.sel end
-- 세 칸: 토끼 자동(기본) · 직접 고르기 · 모두 빼기(끄기, CDB.mode = "off")
local function AutoMode() return not (CDB and (CDB.mode == "manual" or CDB.mode == "off")) end

local NEAR = 4      -- 지도 % : 이만큼 가까운 보고는 가는 길에 들러요
local BuildOrderNN
-- 정예 · 던전 · 파티 퀘(아직 안 한 것)는 길 맨 뒤로: 혼자 가다 죽지 않게
-- 파티면 정예 · 파티 퀘도 같이 할 수 있어요 (던전 · 공격대 퀘는 던전 안에 있을 때만)
--   허브/설정: DB.partyHard == false 면 끔
local function PartyHardOK(e)
    if not (e and (e.tag or (e.group and e.group > 1))) then return false end
    if DB and DB.partyHard == false then return false end
    if not (IsInGroup and IsInGroup()) then return false end
    if e.tag == "dungeon" or e.tag == "raid" then
        local ok, inInst = pcall(IsInInstance)
        return ok and inInst and true or false
    end
    return true
end
ns.LQPartyHardOK = PartyHardOK
local function PartyLast(order)
    local solo, party = {}, {}
    for _, id in ipairs(order) do
        local e = byId[id]
        if e and not e.done and (e.tag or (e.group and e.group > 1)) and not PartyHardOK(e) then party[#party + 1] = id
        else solo[#solo + 1] = id end
    end
    for _, id in ipairs(party) do solo[#solo + 1] = id end
    return solo
end

local BuildOrderRaw
local function BuildOrder() return PartyLast(BuildOrderRaw()) end
BuildOrderRaw = function()
    -- 토끼 추천으로 짠 순서가 있으면 그 순서(묶음 순서)를 지켜요
    local rec = CDB and CDB.rec
    if rec and rec.order then
        local order, seen, late = {}, {}, {}
        for _, id in ipairs(rec.order) do
            local e = byId[id]
            if e and Sel()[id] and not e.failed then
                seen[id] = true
                -- 추천 뒤에 다 한 퀘(반납 NPC가 다른 곳일 수 있음)는 맨 뒤로
                if e.done and not (rec.done and rec.done[id]) then late[#late + 1] = id
                else order[#order + 1] = id end
            end
        end
        -- 추천 밖에서 직접 고른 퀘는 가까운 순으로 뒤에
        for _, id in ipairs(BuildOrderNN()) do if not seen[id] then order[#order + 1] = id end end
        for _, id in ipairs(late) do order[#order + 1] = id end
        return order
    end
    return BuildOrderNN()
end

BuildOrderNN = function()
    local m = PlayerMap()
    local px, py = PlayerXY(m)
    local todo, turn, todoUnknown, turnUnknown = {}, {}, {}, {}
    for _, e in ipairs(log) do
        if e.id and Sel()[e.id] and not e.failed then
            local x, y = QuestPos(e, m)
            if x then
                local list = e.done and turn or todo
                list[#list + 1] = { id = e.id, x = x, y = y }
            else
                local list = e.done and turnUnknown or todoUnknown
                list[#list + 1] = e.id
            end
        end
    end
    local order = {}
    local cx, cy = px or 50, py or 50
    local function nearest(list)
        local bi, bd = nil, math.huge
        for i, k in ipairs(list) do
            local d = (k.x - cx) ^ 2 + (k.y - cy) ^ 2
            if d < bd then bi, bd = i, d end
        end
        return bi, bd
    end
    local function take(list, i)
        local k = table.remove(list, i)
        order[#order + 1] = k.id; cx, cy = k.x, k.y
    end
    -- 1) 할 일 먼저 (가까운 순). 바로 옆에 보고할 곳이 있으면 그때 들러요
    while #todo > 0 do
        local ti, td = nearest(turn)
        if ti and td <= NEAR * NEAR then take(turn, ti)
        else take(todo, (nearest(todo))) end
    end
    local ti, td = nearest(turn)
    while ti and td <= NEAR * NEAR do take(turn, ti); ti, td = nearest(turn) end
    -- 2) 위치 모르는 할 일
    for _, id in ipairs(todoUnknown) do order[#order + 1] = id end
    -- 3) 남은 보고는 맨 끝에 한 번에 (가까운 순)
    while #turn > 0 do take(turn, (nearest(turn))) end
    for _, id in ipairs(turnUnknown) do order[#order + 1] = id end
    return order
end

-- 따라가는 중인 길 (퀘스트를 반납하면 저절로 빠져요)
local function Route()
    if not (CDB and CDB.route) then return {} end
    local out = {}
    for _, id in ipairs(CDB.route) do
        local e = byId[id]
        if e and Sel()[id] then out[#out + 1] = e end
    end
    return out
end

----------------------------------------------------------------------
-- 지도 그림 (지역 지도 조각을 이어 붙임)
----------------------------------------------------------------------
local function PaintMapArt(panel, m)
    panel.tiles = panel.tiles or {}
    for _, t in ipairs(panel.tiles) do t:Hide() end
    panel.noArt:Show()
    if not (m and C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures) then return end
    local ok, layers = pcall(C_Map.GetMapArtLayers, m)
    local ok2, files = pcall(C_Map.GetMapArtLayerTextures, m, 1)
    if not (ok and ok2 and layers and layers[1] and files and #files > 0) then return end
    local ly = layers[1]
    local cols = math.ceil(ly.layerWidth / ly.tileWidth)
    local W, H = panel:GetWidth(), panel:GetHeight()
    local sx, sy = W / ly.layerWidth, H / ly.layerHeight
    for i, file in ipairs(files) do
        local t = panel.tiles[i]
        if not t then t = panel.art:CreateTexture(nil, "BACKGROUND", nil, 1); panel.tiles[i] = t end
        local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
        t:SetTexture(file)
        t:SetSize(ly.tileWidth * sx, ly.tileHeight * sy)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", panel.art, "TOPLEFT", c * ly.tileWidth * sx, -r * ly.tileHeight * sy)
        t:SetVertexColor(0.86, 0.82, 0.78, 1)
        t:Show()
    end
    panel.noArt:Hide()

    -- 밝혀진 지도: 가 본 곳(게임) + 안 가 본 곳(밝힌 지도 자료)을 모두 덮어요
    panel.ov = panel.ov or {}
    for _, t in ipairs(panel.ov) do t:Hide() end
    local TW, TH = ly.tileWidth or 256, ly.tileHeight or 256
    local n = 0
    local function fileSize(px)
        local f = 16
        while f < px do f = f * 2 end
        return f
    end
    local function Draw(width, height, offX, offY, files)
        local wide, tall = math.ceil(width / TW), math.ceil(height / TH)
        for j = 1, tall do
            local ph, fh
            if j < tall then ph, fh = TH, TH
            else ph = height % TH; if ph == 0 then ph = TH end; fh = fileSize(ph) end
            for k = 1, wide do
                local pw, fw
                if k < wide then pw, fw = TW, TW
                else pw = width % TW; if pw == 0 then pw = TW end; fw = fileSize(pw) end
                local file = files[(j - 1) * wide + k]
                if file then
                    n = n + 1
                    local t = panel.ov[n]
                    if not t then t = panel.art:CreateTexture(nil, "BACKGROUND", nil, 2); panel.ov[n] = t end
                    t:SetTexture(file, nil, nil, "TRILINEAR")
                    t:SetTexCoord(0, pw / fw, 0, ph / fh)
                    t:SetSize(pw * sx, ph * sy)
                    t:ClearAllPoints()
                    t:SetPoint("TOPLEFT", panel.art, "TOPLEFT", (offX + TW * (k - 1)) * sx, -(offY + TH * (j - 1)) * sy)
                    t:SetVertexColor(0.86, 0.82, 0.78, 1)
                    t:Show()
                end
            end
        end
    end
    local done = {}
    if C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures then
        local ok3, list = pcall(C_MapExplorationInfo.GetExploredMapTextures, m)
        if ok3 and type(list) == "table" then
            for _, info in ipairs(list) do
                local w, h, x, y = info.textureWidth or 0, info.textureHeight or 0, info.offsetX or 0, info.offsetY or 0
                done[w .. ":" .. h .. ":" .. x .. ":" .. y] = true
                Draw(w, h, x, y, info.fileDataIDs or {})
            end
        end
    end
    local artID = C_Map.GetMapArtID and select(2, pcall(C_Map.GetMapArtID, m))
    local zone = ns.reveal and artID and ns.reveal[artID]
    if zone then
        for key, files in pairs(zone) do
            if not done[key] then
                local w, h, x, y = strsplit(":", key)
                local ids = {}
                for id in files:gmatch("%d+") do ids[#ids + 1] = tonumber(id) end
                Draw(tonumber(w), tonumber(h), tonumber(x), tonumber(y), ids)
            end
        end
    end
end

local function MakeMapPanel(parent, w, h)
    local p = CreateFrame("Frame", nil, parent)
    p:SetSize(w, h)
    if p.SetClipsChildren then p:SetClipsChildren(true) end
    RR(p, 12, { 0.18, 0.23, 0.15 }, "BACKGROUND", 0, 0)
    p.art = CreateFrame("Frame", nil, p); p.art:SetAllPoints()
    p.noArt = Font(p, 12, DIM); p.noArt:SetPoint("CENTER"); p.noArt:SetText("지도를 못 그렸어요")
    local shade = p.art:CreateTexture(nil, "BORDER")
    shade:SetTexture(WHITE); shade:SetAllPoints(); shade:SetVertexColor(0.07, 0.05, 0.05, 0.12)
    p.layer = CreateFrame("Frame", nil, p); p.layer:SetAllPoints(); p.layer:SetFrameLevel(p:GetFrameLevel() + 3)
    -- 던전 층 넘기기 (층이 여럿인 던전만)
    p.floorBtn = CreateFrame("Button", nil, p)
    p.floorBtn:SetSize(70, 22); p.floorBtn:SetPoint("BOTTOMRIGHT", -8, 8)
    p.floorBtn:SetFrameLevel(p:GetFrameLevel() + 8)
    p.floorBtn.bg = RR(p.floorBtn, 9, CHIP, "BACKGROUND", 0, 0)
    p.floorBtn.fs = Font(p.floorBtn, 12, P.tx); p.floorBtn.fs:SetPoint("CENTER")
    p.floorBtn:SetScript("OnClick", function()
        p.dunFloor = (p.dunFloor or 1) + 1; p.dunArt = nil      -- 다음 지도 갱신(0.25초)에 다시 그려요
    end)
    p.floorBtn:Hide()
    p.dots, p.marks = {}, {}
    p.me = p.layer:CreateTexture(nil, "OVERLAY", nil, 3)
    p.me:SetTexture("Interface\\MINIMAP\\MinimapArrow"); p.me:SetSize(22, 22)
    return p
end

local function MapPoint(p, x, y) return x / 100 * p:GetWidth(), -y / 100 * p:GetHeight() end

local function MapMark(p, i)
    local mk = p.marks[i]
    if not mk then
        mk = CreateFrame("Frame", nil, p.layer)
        mk:SetSize(22, 22); mk:SetFrameLevel(p.layer:GetFrameLevel() + 2)
        mk.glow = mk:CreateTexture(nil, "BACKGROUND"); mk.glow:SetTexture(MEDIA .. "circle")
        mk.glow:SetPoint("TOPLEFT", -4, 4); mk.glow:SetPoint("BOTTOMRIGHT", 4, -4)
        mk.disc = mk:CreateTexture(nil, "BORDER"); mk.disc:SetTexture(MEDIA .. "circle"); mk.disc:SetAllPoints()
        mk.n = Num(mk, 13, P.ink); mk.n:SetPoint("CENTER", 0, 0); mk.n:SetShadowColor(0, 0, 0, 0)
        p.marks[i] = mk
    end
    return mk
end

local function MapDots(p, pts)
    local n = 0
    for i = 2, #pts do
        local a, b = pts[i - 1], pts[i]
        local ax, ay = MapPoint(p, a[1], a[2])
        local bx, by = MapPoint(p, b[1], b[2])
        local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
        local cnt = math.floor(len / 9)
        for j = 1, cnt - 1 do
            local t = j / cnt
            n = n + 1
            local d = p.dots[n]
            if not d then
                d = p.layer:CreateTexture(nil, "ARTWORK"); d:SetTexture(MEDIA .. "circle"); d:SetSize(4, 4)
                d:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 0.9); p.dots[n] = d
            end
            d:ClearAllPoints(); d:SetPoint("CENTER", p.layer, "TOPLEFT", ax + (bx - ax) * t, ay + (by - ay) * t); d:Show()
        end
    end
    for i = n + 1, #p.dots do p.dots[i]:Hide() end
end

----------------------------------------------------------------------
-- 고르기 판
----------------------------------------------------------------------
local board
local ROW_H, SEC_H = 44, 24
local zoneSel = nil            -- nil = 알아서 / "all" / "turnin" / 지역 이름
local onlyEasy, onlySolo = false, false
-- 목록 정렬 (판 검색 칸 옆 메뉴 · 기억): near 가까운 순 / low 레벨 낮은 순 / high 레벨 높은 순
--   grade 등급: 일반 먼저 / gradeHi 등급: 정예 · 던전 먼저
local sortBy = "near"
local GRADE = { elite = 2, dungeon = 3, raid = 4 }
local SORTS = {
    { "near", "가까운 순" }, { "low", "레벨 낮은 순" }, { "high", "레벨 높은 순" },
    { "grade", "등급: 일반 먼저" }, { "gradeHi", "등급: 정예 · 던전 먼저" },
}

local function Visible(e, m)
    -- 실패한 퀘도 보여요 (목록 맨 아래 "실패" 묶음) — 블리자드 퀘스트 창 대신이라 받은 퀘는 다
    if onlyEasy then local _, k = Diff(e); if k ~= "easy" then return false end end
    if onlySolo and ((e.group and e.group > 1) or e.tag) then return false end
    return true
end

-- 퀘스트 일지의 지역 머리별로 할 일 · 보고 수
local function ZoneStats()
    local z, order = {}, {}
    for _, e in ipairs(log) do
        if not e.failed then
            local k = ZoneKey(e)
            if not z[k] then z[k] = { name = k, todo = 0, done = 0 }; order[#order + 1] = z[k] end
            if e.done then z[k].done = z[k].done + 1 else z[k].todo = z[k].todo + 1 end
        end
    end
    return z, order
end

local function HereName()
    return MapName(PlayerMap()) or ZoneText()
end

-- 고른 지역 (안 골랐으면: 지금 지역에 퀘가 있으면 거기, 없으면 할 일이 가장 많은 지역)
local function CurZone()
    if zoneSel and zoneSel:find("^party") and not (IsInGroup and IsInGroup()) then zoneSel = nil end
    if zoneSel then return zoneSel end
    local z, order = ZoneStats()
    local here = HereName()
    if z[here] and (z[here].todo + z[here].done) > 0 then return here end
    local best
    for _, v in ipairs(order) do if v.todo > 0 and (not best or v.todo > best.todo) then best = v end end
    return best and best.name or "all"
end

local function BuildItems()
    local m = PlayerMap()
    local px, py = PlayerXY(m)
    -- 검색: 모든 지역에서 퀘 이름 · 목표 · 반납 NPC · 지역 이름으로 찾아 지역별로 묶어요
    local q = board and board.query
    if q and q ~= "" then
        local groups, zorder, total = {}, {}, 0
        for _, e in ipairs(log) do
            local hay = { e.title or "" }
            for _, o in ipairs(e.objs or {}) do hay[#hay + 1] = o.text or "" end
            local npc = e.done and TurnNpc(e); if npc then hay[#hay + 1] = npc end
            local z = ZoneKey(e); hay[#hay + 1] = z
            if table.concat(hay, "\n"):lower():find(q, 1, true) then
                local x, y, src = QuestPos(e, m)
                e._x, e._y, e._src = x, y, src
                e._d = (x and px) and ((x - px) ^ 2 + (y - py) ^ 2) or 1e9
                if not groups[z] then groups[z] = {}; zorder[#zorder + 1] = z end
                table.insert(groups[z], e); total = total + 1
            end
        end
        local here = MapName(m) or ZoneText()
        table.sort(zorder, function(a, b)
            if (a == here) ~= (b == here) then return a == here end
            return #groups[a] > #groups[b]
        end)
        local items = {}
        for _, z in ipairs(zorder) do
            local list = groups[z]
            table.sort(list, function(a, b)
                if (a.done and true or false) ~= (b.done and true or false) then return not a.done end
                return a._d < b._d
            end)
            items[#items + 1] = { sec = "📍 " .. z, count = #list }
            for _, e in ipairs(list) do items[#items + 1] = { e = e } end
        end
        if board.empty then
            board.empty:SetText(total == 0 and ns.T("\"%s\" 퀘는 퀘스트 목록에 없어요\n받은 퀘만 찾아요 · 오른쪽 X를 누르면 전체 목록"):format(board.queryRaw or q)
                or "여기엔 퀘가 없어요.\n왼쪽에서 다른 지역을 골라 보세요.")
        end
        return items
    end
    if board and board.empty then board.empty:SetText("여기엔 퀘가 없어요.\n왼쪽에서 다른 지역을 골라 보세요.") end
    local sel = CurZone()
    local todo, done, fails = {}, {}, {}
    for _, e in ipairs(log) do
        if Visible(e, m) then
            local inSel
            if sel:find("^party") then inSel = ns.PQ and ns.PQ.Has(e, sel:match("^party:(.+)$")) or false
            else inSel = sel == "all" or sel == "turnin" or ZoneKey(e) == sel end
            if inSel and not (sel == "turnin" and not e.done) then
                local x, y, src = QuestPos(e, m)
                e._x, e._y, e._src = x, y, src
                e._d = (x and px) and ((x - px) ^ 2 + (y - py) ^ 2) or 1e9
                if e.failed then fails[#fails + 1] = e
                elseif e.done then done[#done + 1] = e else todo[#todo + 1] = e end
            end
        end
    end
    local function sorter(a, b)
        if sortBy == "xp" then return (a.xp or 0) > (b.xp or 0) end
        if sortBy == "grade" or sortBy == "gradeHi" then   -- 등급 (일반 1 · 정예 2 · 던전 3 · 공격대 4), 같으면 레벨 낮은 순
            local ga, gb = GRADE[a.tag or ""] or 1, GRADE[b.tag or ""] or 1
            if ga ~= gb then if sortBy == "grade" then return ga < gb else return ga > gb end end
        end
        if sortBy == "low" or sortBy == "high" or sortBy == "grade" or sortBy == "gradeHi" then
            -- 레벨 (같은 레벨이면 가까운 순) · 레벨 모르는 퀘는 맨 뒤
            local la, lb = a.level or 0, b.level or 0
            if la <= 0 then la = (sortBy == "high") and -1 or 999 end
            if lb <= 0 then lb = (sortBy == "high") and -1 or 999 end
            if la ~= lb then if sortBy == "high" then return la > lb else return la < lb end end
        end
        if a._d ~= b._d then return a._d < b._d end
        return (a.title or "") < (b.title or "")
    end
    table.sort(todo, sorter); table.sort(done, sorter)
    local items = {}
    local function sec(t, list)
        items[#items + 1] = { sec = t, count = #list }
        for _, e in ipairs(list) do items[#items + 1] = { e = e } end
    end
    local label = (sel == "all" and "모든 지역") or (sel == "turnin" and nil) or (sel == "party" and "파티와 같은 퀘")
        or (sel:find("^party:") and (sel:sub(7) .. "와 같은 퀘")) or sel
    if sel == "turnin" then
        sec("완료한 퀘", done)
    else
        sec(label .. " · 할 일", todo)
        if #done > 0 or sel ~= "all" then sec(label .. " · 완료", done) end
        if #fails > 0 then sec("|cffff8f8f" .. label .. " · 실패|r", fails) end
    end
    return items
end

local RefreshBoard, RefreshTracker

----------------------------------------------------------------------
-- 파티원과 같은 퀘 (A: 줄에 파티원 얼굴 · B: 왼쪽 "파티와 같은 퀘" 칸)
--   같은 퀘인지는 게임이 알려줘요 (상대 애드온 없어도) · 진행도(3/8)는 상대도 르엘 UI면
--   파티 애드온 채널로 조용히 주고받아요 (채팅창엔 안 보여요)
----------------------------------------------------------------------
do
    local PQ = { cache = {}, at = 0, remote = {}, members = {}, self = {} }
    -- 내가 보낸 메시지가 나한테도 돌아와요: 이 번호로 "나"를 알아봐요 (이름이 숨겨져도)
    local TOKEN = tostring(math.random(100000, 999999)) .. tostring(math.floor((GetTime() or 0) * 10) % 1000)
    ns.PQ = PQ
    local PREFIX = "LeelQP"
    local function Short(n) return type(n) == "string" and (n:gsub("%-.*$", "")) or nil end
    local function Secret(v) return issecretvalue and issecretvalue(v) end
    -- 파티원 이름 (게임이 이름을 숨기면 nil)
    local function UName(unit)
        local ok, n = pcall(UnitName, unit)
        if not ok or n == nil or Secret(n) then return nil end
        return Short(n)
    end
    local function OnQuest(unit, e)
        -- 상대도 르엘 UI면 받은 목록이 제일 정확해요 (멀리 있어도 돼요)
        local rq0 = PQ.remote[UName(unit) or ""]
        if rq0 and e.id then return rq0.q[e.id] ~= nil end
        if C_QuestLog and C_QuestLog.IsUnitOnQuest and e.id then
            local ok, r = pcall(C_QuestLog.IsUnitOnQuest, unit, e.id)
            if ok and r ~= nil then return r and true or false end
        end
        if IsUnitOnQuest then
            local idx = e.index
            if e.id and GetQuestLogIndexByID then local ok, r = pcall(GetQuestLogIndexByID, e.id); if ok and r and r > 0 then idx = r end end
            if idx then local ok, r = pcall(IsUnitOnQuest, idx, unit); if ok and r ~= nil then return r == 1 or r == true end end
        end
        return false
    end
    function PQ.Build(force)
        local now = GetTime()
        if not force and now - PQ.at < 1 then return end
        PQ.at = now; PQ.cache = {}; PQ.members = {}
        if not (IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid()) then return end
        local seen = {}
        local function Add(m, has)
            PQ.members[#PQ.members + 1] = m
            seen[m.name] = true
            for _, e in ipairs(log) do
                if e.id and not e.failed and has(e) then
                    PQ.cache[e.id] = PQ.cache[e.id] or {}
                    table.insert(PQ.cache[e.id], m)
                    if e.done then m.done = m.done + 1 else m.todo = m.todo + 1 end
                end
            end
        end
        for i = 1, 4 do
            local un = "party" .. i
            local nm = UnitExists(un) and UName(un)
            if nm then
                local okC, _, cls = pcall(UnitClass, un)
                if not okC or Secret(cls) then cls = nil end
                local r = PQ.remote[nm]
                Add({ unit = un, name = nm, cls = cls or (r and r.cls), todo = 0, done = 0 }, function(e) return OnQuest(un, e) end)
            end
        end
        -- 게임이 이름을 숨겨도, 진행도를 보내 준 파티원(르엘 UI)은 보여요 (실제 파티 인원까지만)
        local n = 0
        for i = 1, 4 do if UnitExists("party" .. i) then n = n + 1 end end
        for who, r in pairs(PQ.remote) do
            if not seen[who] and not PQ.self[who] and #PQ.members < n and r.cls ~= nil then
                Add({ name = who, cls = r.cls, todo = 0, done = 0 }, function(e) return r.q[e.id] ~= nil end)
            end
        end
    end
    function PQ.Of(e) PQ.Build(); return e and e.id and PQ.cache[e.id] or nil end
    function PQ.Has(e, name)
        local l = PQ.Of(e)
        if not l then return false end
        if not name then return #l > 0 end
        for _, m in ipairs(l) do if m.name == name then return true end end
        return false
    end
    function PQ.Prog(m, id)
        local r = PQ.remote[m.name]
        local q = r and r.q[id]
        if not q then return nil end
        if q.done then return "|cff8fe899완료|r" end
        return (q.prog and q.prog ~= "") and q.prog or "하는 중"
    end
    -- 파티원 진행률 (0~1) · 목표별 "3/8" 목록 · 모르면 nil (상대가 르엘 UI가 아니면)
    function PQ.Ratio(m, id)
        local r = PQ.remote[m.name]
        local q = r and r.q[id]
        if not q then return nil end
        if q.done then return 1, {} end
        local have, need, list = 0, 0, {}
        for a, b in (q.prog or ""):gmatch("(%d+)/(%d+)") do
            a, b = tonumber(a), tonumber(b)
            if b and b > 0 then have = have + math.min(a, b); need = need + b end
            list[#list + 1] = { a, b }
        end
        return need > 0 and (have / need) or 0, list
    end
    function PQ.ClassCol(cls)
        local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
        return c and { c.r, c.g, c.b } or { 0.8, 0.75, 0.72 }
    end
    -- 진행도 보내기 (2초에 한 번 몰아서)
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
    local function Chan()
        if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not IsInGroup(LE_PARTY_CATEGORY_HOME) then return "INSTANCE_CHAT" end
        return "PARTY"
    end
    function PQ.Send()
        if not (IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid()) then return end
        if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
        if DB and DB.partyShare == false then   -- 허브: 내 진행 보내기 끔 → 파티원 쪽 내 숫자도 한 번 지워요
            if not PQ.cleared then PQ.cleared = true; pcall(C_ChatInfo.SendAddonMessage, PREFIX, "N|", Chan()) end
            return
        end
        PQ.cleared = nil
        local parts = {}
        for _, e in ipairs(log) do
            if e.id and not e.failed then
                local t = e.id .. ":" .. (e.done and "1" or "0")
                if not e.done then
                    local pr = {}
                    for _, o in ipairs(e.objs or {}) do if o.have and o.need then pr[#pr + 1] = o.have .. "/" .. o.need end end
                    if #pr > 0 then t = t .. ":" .. table.concat(pr, ",") end
                end
                parts[#parts + 1] = t
            end
        end
        local msgs, cur = {}, ""
        for _, t in ipairs(parts) do
            if #cur + #t + 1 > 230 then msgs[#msgs + 1] = cur; cur = "" end
            cur = (cur == "") and t or (cur .. ";" .. t)
        end
        msgs[#msgs + 1] = cur
        local ch = Chan()
        local _, myCls = UnitClass("player")
        if type(myCls) == "string" and not Secret(myCls) then pcall(C_ChatInfo.SendAddonMessage, PREFIX, "C|" .. myCls .. "|" .. TOKEN, ch) end
        for i, m in ipairs(msgs) do pcall(C_ChatInfo.SendAddonMessage, PREFIX, (i == 1 and "N" or "A") .. "|" .. m, ch) end
    end
    local pend
    function PQ.SoonSend()
        if pend then return end
        pend = true
        C_Timer.After(2, function() pend = nil; PQ.Send() end)
    end
    -- 허브에서 "내 진행도 보내기"를 바꾸면 바로 보내기 (켬 = 지금 진행도 · 끔 = 파티원 쪽에서 지우기)
    _G.LeelQuestShareChanged = function() PQ.cleared = nil; PQ.SoonSend() end
    local function Repaint()
        PQ.at = 0
        if board and board:IsShown() and RefreshBoard then RefreshBoard() end
        if RefreshTracker and _G.ForgLevelingFrame and _G.ForgLevelingFrame:IsShown() then pcall(RefreshTracker) end
    end
    local f = CreateFrame("Frame")
    f:RegisterEvent("CHAT_MSG_ADDON")
    f:RegisterEvent("GROUP_ROSTER_UPDATE")
    f:RegisterEvent("UNIT_QUEST_LOG_CHANGED")
    f:SetScript("OnEvent", function(_, ev, a1, a2, _, a4)
        if ev == "CHAT_MSG_ADDON" then
            if a1 ~= PREFIX or type(a2) ~= "string" then return end
            local who = Short(a4)
            if not who or PQ.self[who] then return end
            local okMe, me = pcall(UName, "player")
            if okMe and me and who == me then return end
            local kind, data = a2:match("^(%a)|(.*)$")
            if not kind then return end
            local r = PQ.remote[who]
            if kind == "C" then   -- 직업 · 번호 (번호가 내 것이면 나예요)
                local cls, tok = data:match("^(%u+)|?(%d*)$")
                if tok and tok == TOKEN then PQ.self[who] = true; PQ.remote[who] = nil; Repaint(); return end
                r = r or { q = {} }; PQ.remote[who] = r
                r.cls = cls; Repaint(); return
            end
            local old = r and r.q or {}
            if kind == "N" or not r then r = { q = {}, cls = r and r.cls }; PQ.remote[who] = r end
            for t in data:gmatch("[^;]+") do
                local id, d, rest = t:match("^(%d+):(%d)(.*)$")
                if id then
                    id = tonumber(id)
                    local was = old[id]
                    r.q[id] = { done = d == "1", prog = (rest:gsub("^:", ""):gsub(",", " · ")) }
                    -- 허브: 파티원이 같은 퀘를 다 하면 알림 (처음 받은 목록은 알리지 않아요)
                    if DB and DB.partyToast and d == "1" and was and not was.done and byId and byId[id] then
                        Print(ns.T("|cff8fe899%s|r 님이 [%s] 다 했어요"):format(who, byId[id].title or "?"))
                        if PlaySound and not DB.sndOff then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE) or 878, "Master") end
                    end
                end
            end
            Repaint()
        elseif ev == "GROUP_ROSTER_UPDATE" then
            -- 파티를 나간 사람 지우기 (이름이 숨겨지면 못 가려서 그대로 둬요)
            if not (IsInGroup and IsInGroup()) then wipe(PQ.remote)
            else
                local keep, blind = {}, false
                for i = 1, 4 do
                    if UnitExists("party" .. i) then
                        local nm = UName("party" .. i)
                        if nm then keep[nm] = true else blind = true end
                    end
                end
                if not blind then for nm in pairs(PQ.remote) do if not keep[nm] then PQ.remote[nm] = nil end end end
            end
            PQ.SoonSend(); Repaint()
        else
            C_Timer.After(0.3, Repaint)
        end
    end)
end

-- 퀘스트 하나 포기 (확인 없이 · 정리하기에서 확인 창을 따로 띄워요)
ns.LQAbandon = function(q)
    local ok = false
    if C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.SetAbandonQuest and C_QuestLog.AbandonQuest and q.id then
        ok = pcall(function() C_QuestLog.SetSelectedQuest(q.id); C_QuestLog.SetAbandonQuest(); C_QuestLog.AbandonQuest() end)
    end
    if not ok and SelectQuestLogEntry and SetAbandonQuest and _G.AbandonQuest then
        local idx = q.index
        if q.id and GetQuestLogIndexByID then
            local okI, r = pcall(GetQuestLogIndexByID, q.id); if okI and r and r > 0 then idx = r end
        end
        if idx then ok = pcall(function() SelectQuestLogEntry(idx); SetAbandonQuest(); _G.AbandonQuest() end) end
    end
    if ok and CDB and CDB.sel and q.id then CDB.sel[q.id] = nil end
    return ok
end
-- 버려도 되는 퀘: 내 레벨에 회색인 정예 · 던전 · 파티 퀘 (아직 안 끝낸 것)
ns.LQJunk = function(e)
    local _, _, dc = Diff(e)
    return dc == "grey" and not e.done and not e.failed and (e.tag or (e.group and e.group > 1)) and true or false
end

-- 퀘스트 포기 (확인 창을 한 번 거쳐요)
local function LeelAbandon(e)
    if not (e and e.title) then return end
    StaticPopupDialogs["LEELQ_ABANDON"] = {
        text = ns.T("|cfff2b3c2%s|r\n\n이 퀘스트를 포기할까요?\n진행한 목표와 받은 퀘스트 아이템이 사라져요."),
        button1 = ns.T.EN() and "Abandon" or "포기", button2 = ns.T("취소"),
        OnAccept = function(_, data)
            local q = data
            local ok = false
            -- 새 방식
            if C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.SetAbandonQuest and C_QuestLog.AbandonQuest and q.id then
                ok = pcall(function()
                    C_QuestLog.SetSelectedQuest(q.id); C_QuestLog.SetAbandonQuest(); C_QuestLog.AbandonQuest()
                end)
            end
            -- 옛 방식 (퀘스트 일지 칸 번호)
            if not ok and SelectQuestLogEntry and SetAbandonQuest and _G.AbandonQuest then
                local idx = q.index
                if q.id and GetQuestLogIndexByID then
                    local okI, r = pcall(GetQuestLogIndexByID, q.id); if okI and r and r > 0 then idx = r end
                end
                if idx then ok = pcall(function() SelectQuestLogEntry(idx); SetAbandonQuest(); _G.AbandonQuest() end) end
            end
            if ok then
                Print(q.title .. " 퀘스트를 포기했어요.")
                if CDB and CDB.sel then CDB.sel[q.id] = nil end
            else
                Print("퀘스트를 포기하지 못했어요. 퀘스트 일지에서 직접 포기해 주세요.")
            end
        end,
        timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
    }
    StaticPopup_Show("LEELQ_ABANDON", e.title, nil, { id = e.id, title = e.title, index = e.index })
end

local function Row(i)
    local r = board.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, board.list)
    r:SetHeight(ROW_H)
    r.bg = RR(r, 11, CHIP, "BACKGROUND", 0, 0)
    r.sel = RR(r, 11, P.acc, "BACKGROUND", -1, -1)
    r.ck = CreateFrame("Button", nil, r); r.ck:SetSize(20, 20); r.ck:SetPoint("LEFT", 10, 0)
    r.ck:SetHitRectInsets(-8, -8, -12, -12)
    r.ck:SetFrameLevel(r:GetFrameLevel() + 3)
    r.ckE = RR(r.ck, 6, P.acc, "ARTWORK", 0, 0)
    r.ckF = RR(r.ck, 5, { 0.173, 0.133, 0.125 }, "ARTWORK", 1, 2)
    r.ckM = r.ck:CreateTexture(nil, "OVERLAY"); r.ckM:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    r.ckM:SetSize(22, 22); r.ckM:SetPoint("CENTER", 1, 0); r.ckM:SetDesaturated(true); r.ckM:SetVertexColor(P.ink[1], P.ink[2], P.ink[3], 1)
    r.title = Font(r, 13, P.tx); r.title:SetPoint("TOPLEFT", 40, -7); r.title:SetJustifyH("LEFT"); r.title:SetWordWrap(false)
    r.sub = Font(r, 11, DIM); r.sub:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3); r.sub:SetJustifyH("LEFT"); r.sub:SetWordWrap(false)
    r.xp = Num(r, 15, P.accHi); r.xp:SetPoint("RIGHT", -10, 0)
    r.c1 = MakeChip(r); r.c2 = MakeChip(r); r.cls = MakeChip(r)
    -- 포기 단추 (오른쪽 끝 작은 X)
    r.ab = CreateFrame("Button", nil, r); r.ab:SetSize(20, 20); r.ab:SetPoint("RIGHT", -6, 0)
    r.ab:SetFrameLevel(r:GetFrameLevel() + 3)
    r.abi = r.ab:CreateTexture(nil, "ARTWORK"); r.abi:SetTexture(MEDIA .. "hb_x"); r.abi:SetSize(11, 11); r.abi:SetPoint("CENTER")
    r.abi:SetVertexColor(0.6, 0.5, 0.48, 1)
    r.ab:SetScript("OnEnter", function(self)
        r.abi:SetVertexColor(1, 0.55, 0.55, 1)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); ns.T.Set(GameTooltip, "퀘스트 포기", 1, 0.6, 0.6); GameTooltip:Show()
    end)
    r.ab:SetScript("OnLeave", function() r.abi:SetVertexColor(0.6, 0.5, 0.48, 1); GameTooltip:Hide() end)
    r.ab:SetScript("OnClick", function() local e = r.item and r.item.e; if e then LeelAbandon(e) end end)
    r.qi = r:CreateTexture(nil, "OVERLAY"); r.qi:SetTexture(MEDIA .. "q_turnin"); r.qi:SetSize(19, 19); r.qi:Hide()
    -- 섹션 머리
    r.secText = Font(r, 12, P.tx2); r.secText:SetPoint("LEFT", 4, 0)
    r.secN = MakeChip(r)
    r:RegisterForClicks("LeftButtonUp")
    -- 줄을 누르면 펼치기 / 접기 (목표 · 가는 길 · 내용 · 보상 · 공유 · 포기)
    r:SetScript("OnClick", function(self)
        if self.item and self.item.sec then return end
        local e = self.item and self.item.e
        if not (e and e.id) then return end
        board.expanded = (board.expanded ~= e.id) and e.id or nil
        RefreshBoard()
    end)
    -- 네모를 누르면 길에 넣기 / 빼기
    r.ck:SetScript("OnClick", function()
        local self = r
        if board.cleanMode then   -- 정리 중: 네모 = 포기할 퀘 고르기
            local e = self.item and self.item.e
            if e and e.id then board.cleanSel[e.id] = not board.cleanSel[e.id] or nil; RefreshBoard() end
            return
        end
        if self.item and self.item.sec then return end
        local e = self.item and self.item.e
        if not (e and e.id) then return end
        if e.failed then Print("실패한 퀘는 길에 넣을 수 없어요. 줄을 눌러 [포기]한 뒤 다시 받아요.") return end
        if CDB.mode ~= "manual" then CDB.mode = "manual" end   -- 네모를 누르면 직접 고르기로
        Sel()[e.id] = not Sel()[e.id] or nil
        if board.Rebuild then board.Rebuild() else RefreshBoard(); RefreshTracker() end   -- 길은 저절로 다시
    end)
    r:SetScript("OnEnter", function(self)
        local e = self.item and self.item.e
        if not e then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        ns.T.Set(GameTooltip, e.title, 1, 0.84, 0.88)
        ns.T.Add(GameTooltip, ns.T("레벨 %d · %s"):format(e.level or 0, ZoneKey(e)), 0.84, 0.63, 0.61)
        for _, o in ipairs(e.objs) do
            local t = (o.have and o.need) and ("%s %d/%d"):format(o.text, o.have, o.need) or o.text
            if o.done then ns.T.Add(GameTooltip, "(완료) " .. t, 0.6, 0.85, 0.6) else ns.T.Add(GameTooltip, "· " .. t, 1, 1, 1) end
        end
        if e.done then ns.T.Add(GameTooltip, "완료했어요 · 반납하러 가요", 0.95, 0.7, 0.76) end
        if e.xp then ns.T.Add(GameTooltip, "경험치 +" .. (BreakUpLargeNumbers and BreakUpLargeNumbers(e.xp) or e.xp), 1, 0.84, 0.88) end
        local pm = ns.PQ and ns.PQ.Of(e)
        if pm and #pm > 0 then
            ns.T.Add(GameTooltip, " ")
            ns.T.Add(GameTooltip, ns.T("파티 %d명도 하는 중"):format(#pm), 0.95, 0.7, 0.76)
            for _, m in ipairs(pm) do
                local c = ns.PQ.ClassCol(m.cls)
                ns.T.Dbl(GameTooltip, m.name, ns.PQ.Prog(m, e.id) or "하는 중", c[1], c[2], c[3], 0.85, 0.8, 0.78)
            end
        end
        local g = guide[e.key]
        if g and g.npc then ns.T.Add(GameTooltip, ns.T("준 사람: %s (%s %.0f, %.0f)"):format(g.npc, g.zone or "", g.x or 0, g.y or 0), 0.7, 0.7, 0.7) end
        ns.T.Add(GameTooltip, "위치: " .. SRC[e._src or "none"], 0.7, 0.7, 0.7)
        if e._partyAdd and not e.done then ns.T.Add(GameTooltip, "파티 중이라 토끼 자동이 길에 넣었어요", 1, 0.85, 0.35) end
        ns.T.Add(GameTooltip, "이름 누르면 자세히 · 네모 누르면 고르기 / 빼기", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    board.rows[i] = r
    return r
end

local function PaintRow(r, it, w)
    r.item = it
    r:SetWidth(w)
    local isSec = it.sec ~= nil
    for _, t in ipairs(r.bg.tex) do t:SetShown(not isSec) end
    r.ck:SetShown(not isSec); r.title:SetShown(not isSec); r.sub:SetShown(not isSec); r.xp:SetShown(not isSec)
    r.secText:SetShown(isSec)
    if isSec then
        r:SetHeight(SEC_H)
        for _, t in ipairs(r.sel.tex) do t:Hide() end
        r.c1:Hide(); r.c2:Hide(); r.qi:Hide(); r.ab:Hide()
        for _, a in ipairs(r.pav or {}) do a:Hide() end   -- 섹션 머리엔 파티원 얼굴 없음
        r.secText:SetText(it.sec)
        r.secN:ClearAllPoints(); r.secN:SetPoint("LEFT", r.secText, "RIGHT", 6, 0)
        r.secN:Set(tostring(it.count), "grey")
        r:SetAlpha(1)
        return
    end
    r.secN:Hide(); r.ab:Show()
    r:SetHeight(ROW_H)
    local e = it.e
    local on = e.id and Sel()[e.id]
    for _, t in ipairs(r.sel.tex) do t:SetShown(on and true or false) end
    r.bg:SetColor(on and { 0.204, 0.149, 0.165 } or CHIP)
    r.ckF:SetColor(on and P.acc or { 0.173, 0.133, 0.125 })
    r.ckM:SetShown(on and true or false)
    do
        local t, q = e.title or "", board.query
        local a, b
        if q and q ~= "" then a, b = t:lower():find(q, 1, true) end
        if a then t = t:sub(1, a - 1) .. "|cfff2b3c2" .. t:sub(a, b) .. "|r" .. t:sub(b + 1) end
        r.title:SetText(t)
    end
    local prog = Progress(e)
    local where = SRC_ICON[e._src or "none"] .. SRC[e._src or "none"]
    if (e._src or "none") == "none" then
        -- 던전 안 퀘는 "위치 모름" 대신 "던전 안"
        local ok, ii = pcall(IsInInstance)
        local okN, iname = pcall(GetInstanceInfo)
        if ok and ii and okN and iname and e.zone == iname then where = "던전 안" end
    end
    if CurZone() == "all" or CurZone() == "turnin" or CurZone():find("^party") then where = ZoneKey(e) end
    r.sub:SetText((prog ~= "" and (prog .. " · ") or "") .. where)
    r.xp:SetText("")       -- 목록이 좁아서 경험치는 마우스를 올리면 (툴팁)
    local dt, dk, dc = Diff(e)
    r.c1:ClearAllPoints()
    r.c1:SetPoint("RIGHT", r.ab, "LEFT", -4, 0)
    r.c1:Set(dt, dc or dk)
    if e.done then
        r.c2:Hide()
        r.qi:ClearAllPoints(); r.qi:SetPoint("RIGHT", r.c1, "LEFT", -5, 0); r.qi:Show()
    else r.c2:Hide(); r.qi:Hide() end
    -- 회색 퀘(경험치 적음): 줄을 흐리게 · 정예 · 던전 · 파티면 "버려도 돼요"
    local grey = (dc == "grey") and not e.failed
    local junk = grey and not e.done and (e.tag or (e.group and e.group > 1)) and true or false
    if junk then
        r.c2:SetRaw("버려도 돼요", { 0.30, 0.13, 0.15 }, { 1, 0.62, 0.66 })
        r.c2:ClearAllPoints(); r.c2:SetPoint("RIGHT", r.c1, "LEFT", -4, 0)
        r.sub:SetText("|cffa39a96경험치 적음" .. ((e.tag == "dungeon" or e.tag == "raid" or (e.group and e.group > 1)) and " · 파티 필요" or "") .. "|r · " .. r.sub:GetText())
    end
    -- 직업 퀘면 직업 색 알약 + 직업 아이콘
    local cq = ClassQuest(e.id)
    if cq then
        local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[cq.file]
        local cr, cg, cb = cc and cc.r or 0.6, cc and cc.g or 0.6, cc and cc.b or 0.6
        r.cls:SetIcon("Interface\\TargetingFrame\\UI-Classes-Circles", CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[cq.file])
        r.cls:SetRaw(cq.name, { cr * 0.32, cg * 0.32, cb * 0.32 }, { 0.55 + cr * 0.45, 0.55 + cg * 0.45, 0.55 + cb * 0.45 })
        r.cls:ClearAllPoints()
        r.cls:SetPoint("RIGHT", r.qi:IsShown() and r.qi or (r.c2:IsShown() and r.c2 or r.c1), "LEFT", -5, 0)
    else
        r.cls:Hide()
    end
    -- 같은 퀘를 하는 파티원 얼굴 (직업 색 동그라미 + 이름 첫 글자)
    r.pav = r.pav or {}
    local pm = ns.PQ and ns.PQ.Of(e) or {}
    local anchor = r.cls:IsShown() and r.cls or (r.qi:IsShown() and r.qi or (r.c2:IsShown() and r.c2 or r.c1))
    local pw = 0
    for i = 1, 4 do
        local a = r.pav[i]
        local m = pm[i]
        if m and not e.failed then
            if not a then
                a = CreateFrame("Frame", nil, r); a:SetSize(18, 18); a:SetFrameLevel(r:GetFrameLevel() + 2 + (5 - i))
                a.rim = a:CreateTexture(nil, "ARTWORK"); a.rim:SetTexture(MEDIA .. "circle"); a.rim:SetPoint("TOPLEFT", -1.5, 1.5); a.rim:SetPoint("BOTTOMRIGHT", 1.5, -1.5)
                a.rim:SetVertexColor(0.12, 0.09, 0.085, 1)
                a.disc = a:CreateTexture(nil, "ARTWORK", nil, 1); a.disc:SetTexture(MEDIA .. "circle"); a.disc:SetAllPoints()
                a.fs = Font(a, 10, P.ink); a.fs:SetPoint("CENTER", 0, 0); a.fs:SetShadowColor(0, 0, 0, 0)
                r.pav[i] = a
            end
            local c = ns.PQ.ClassCol(m.cls)
            a.disc:SetVertexColor(c[1], c[2], c[3], 1)
            a.fs:SetText(m.name:match("^[%z\1-\127\194-\244][\128-\191]*") or "")
            a:ClearAllPoints()
            if i == 1 then a:SetPoint("RIGHT", anchor, "LEFT", -6, 0) else a:SetPoint("RIGHT", r.pav[i - 1], "LEFT", 5, 0) end
            a:Show()
            pw = pw + ((i == 1) and 24 or 13)
        elseif a then
            a:Hide()
        end
    end
    local right = 30 + r.c1:GetWidth() + (r.qi:IsShown() and 24 or 0) + (r.cls:IsShown() and (r.cls:GetWidth() + 5) or 0) + 10 + pw
        + (r.c2:IsShown() and (r.c2:GetWidth() + 4) or 0)
    r.title:SetWidth(w - 40 - right); r.sub:SetWidth(w - 40 - right)
    r:SetAlpha(grey and 0.6 or 1)
    if e.failed then
        -- 실패: 빨간 "실패" · 흐린 이름 · 네모는 못 눌러요 (펼치면 [포기])
        r.c1:Set("실패", "red")
        r.qi:Hide(); r.cls:Hide()
        r.title:SetTextColor(0.85, 0.62, 0.62)
        r.sub:SetText("|cffff8f8f실패했어요|r · 포기하고 다시 받으면 처음부터 해요")
        r.ckF:SetColor({ 0.12, 0.09, 0.09 }); r.ckM:Hide()
        for _, t in ipairs(r.sel.tex) do t:Hide() end
        r.bg:SetColor({ 0.17, 0.10, 0.11 })
    else
        r.title:SetTextColor(P.tx[1], P.tx[2], P.tx[3])
    end
    -- 파티라서 길에 넣은 어려운 퀘 (토끼 자동)
    if not junk and e._partyAdd and not e.done and not e.failed and AutoMode() then
        r.c2:SetRaw("파티", { 0.30, 0.25, 0.08 }, { 1, 0.85, 0.35 })   -- 짧게 (마우스 = 파티라서 길에 넣었어요)
        r.c2:ClearAllPoints(); r.c2:SetPoint("RIGHT", r.c1, "LEFT", -4, 0)
        -- 칩만큼 이름 · 설명 칸을 줄여서 겹치지 않게
        local tw = r.title:GetWidth() - (r.c2:GetWidth() + 4)
        if tw > 40 then r.title:SetWidth(tw); r.sub:SetWidth(tw) end
    end
    -- 정리 중: 네모가 빨간 휴지통 네모 (고른 것 = 빨갛게)
    if board.cleanMode then
        local cs = board.cleanSel and e.id and board.cleanSel[e.id]
        local RED = { 1, 0.56, 0.62 }
        r.ckE:SetColor(RED)
        r.ckF:SetColor(cs and RED or { 0.173, 0.133, 0.125 })
        r.ckM:SetShown(cs and true or false)
        for _, t in ipairs(r.sel.tex) do t:Hide() end
        r.bg:SetColor(cs and { 0.23, 0.10, 0.12 } or CHIP)
    else
        r.ckE:SetColor(P.acc)
    end
end

----------------------------------------------------------------------
-- 줄 펼치기: 목표 · 가는 길 · 내용 · 보상 · [파티 공유] [포기]
----------------------------------------------------------------------
local MakeDetail, PaintDetail
do
local DET_H = 200
local descOwner = {}   -- 내용 글 → 그 글을 받은 퀘 번호 (다른 퀘 글이 잘못 끼는 걸 막아요)
local function QuestDetailText(e)
    local desc, money, rewards = nil, nil, {}
    -- 목록을 만든 뒤 퀘 순서가 바뀌었을 수 있어서, 퀘 번호(id)로 지금 자리를 다시 찾아요
    local idx = e.index
    if e.id then
        local okI, r = pcall(function()
            return (C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(e.id))
                or (GetQuestLogIndexByID and GetQuestLogIndexByID(e.id))
        end)
        if okI and r and r > 0 then idx = r end
    end
    if not idx then return end
    local prev = GetQuestLogSelection and GetQuestLogSelection()
    pcall(function()
        -- 새 엔진은 퀘 번호로 고르는 쪽만 따르기도 해서 둘 다 골라요
        if e.id and C_QuestLog and C_QuestLog.SetSelectedQuest then pcall(C_QuestLog.SetSelectedQuest, e.id) end
        if SelectQuestLogEntry then SelectQuestLogEntry(idx) end
        if GetQuestLogQuestText then
            local okT, t = pcall(GetQuestLogQuestText, idx)
            desc = okT and t or GetQuestLogQuestText()
        end
        -- 정말 이 퀘 글인지: 같은 글이 이미 다른 퀘 것으로 나왔으면 믿지 않아요
        if desc and desc ~= "" and e.id then
            local owner = descOwner[desc]
            if owner and owner ~= e.id and byId[owner] then desc = false
            else descOwner[desc] = e.id end
        end
        if GetQuestLogRewardMoney then money = GetQuestLogRewardMoney() end
        local n = GetNumQuestLogRewards and GetNumQuestLogRewards() or 0
        for i = 1, math.min(n, 6) do
            local name, tex = GetQuestLogRewardInfo(i)
            local okL, link = pcall(GetQuestLogItemLink, "reward", i)
            if tex then rewards[#rewards + 1] = { name = name, tex = tex, kind = "reward", i = i, link = okL and link or nil } end
        end
        local nc = GetNumQuestLogChoices and GetNumQuestLogChoices() or 0
        for i = 1, math.min(nc, 6 - #rewards) do
            local name, tex = GetQuestLogChoiceInfo(i)
            local okL, link = pcall(GetQuestLogItemLink, "choice", i)
            if tex then rewards[#rewards + 1] = { name = name, tex = tex, kind = "choice", i = i, link = okL and link or nil } end
        end
    end)
    if prev and prev > 0 and SelectQuestLogEntry then pcall(SelectQuestLogEntry, prev) end
    if desc == false then return false, nil, {} end   -- 다른 퀘가 골라져 있었어요: 보상 그림도 그 퀘 것이라 버려요
    return desc, money, rewards
end
local ShareQuest
-- 전투 중엔 게임이 퀘 공유를 막아요 → 기억해 뒀다가 전투가 끝나면 공유
local shareWait = {}
local shareEv = CreateFrame("Frame")
shareEv:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    local list = shareWait; shareWait = {}
    for i, e in ipairs(list) do C_Timer.After(0.3 * i, function() if not InCombatLockdown() then ShareQuest(e) end end) end
end)
function ShareQuest(e)
    -- 파티 공유: 목록을 만든 뒤 퀘 순서가 바뀌었을 수 있어서, 퀘 번호(id)로 지금 자리를 다시 찾아요
    if not (IsInGroup and IsInGroup()) and not (GetNumGroupMembers and GetNumGroupMembers() > 0) then
        Print("파티에 있어야 공유할 수 있어요"); return
    end
    if InCombatLockdown and InCombatLockdown() then
        for _, w in ipairs(shareWait) do if w.id and w.id == e.id then Print(ns.T("전투가 끝나면 %s 퀘를 공유할게요"):format(e.title or "?")) return end end
        shareWait[#shareWait + 1] = e
        shareEv:RegisterEvent("PLAYER_REGEN_ENABLED")
        Print(ns.T("전투 중엔 퀘 공유가 막혀 있어요 · 전투가 끝나면 %s 퀘를 공유할게요"):format(e.title or "?"))
        return
    end
    local id, idx = e.id, nil
    if id then
        local okI, r = pcall(function()
            return (C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id))
                or (GetQuestLogIndexByID and GetQuestLogIndexByID(id))
        end)
        if okI and r and r > 0 then idx = r end
    end
    idx = idx or e.index
    local prev = GetQuestLogSelection and GetQuestLogSelection()
    local pushable, done = nil, false
    local ok, err = pcall(function()
        if id and C_QuestLog and C_QuestLog.SetSelectedQuest then C_QuestLog.SetSelectedQuest(id) end
        if idx and SelectQuestLogEntry then SelectQuestLogEntry(idx) end
        if id and C_QuestLog and C_QuestLog.IsPushableQuest then pushable = C_QuestLog.IsPushableQuest(id)
        elseif GetQuestLogPushable then pushable = GetQuestLogPushable() end
        if pushable == false then return end
        if QuestLogPushQuest then QuestLogPushQuest(); done = true
        elseif C_QuestLog and C_QuestLog.PushQuest then C_QuestLog.PushQuest(id); done = true end
    end)
    if prev and prev > 0 and SelectQuestLogEntry then pcall(SelectQuestLogEntry, prev) end
    if done then Print(e.title .. " 퀘를 파티에 공유했어요")
    elseif pushable == false then Print("이 퀘는 공유할 수 없는 퀘예요 (게임 규칙)")
    else Print("공유가 안 됐어요" .. (err and (" · " .. tostring(err)) or "")) end
end
MakeDetail = function()
    if board.det then return board.det end
    local d = CreateFrame("Frame", nil, board.list)
    d:SetHeight(DET_H)
    d.bg = RR(d, 11, { 0.184, 0.141, 0.149 }, "BACKGROUND", 0, 0)
    d.edge = RR(d, 11, P.acc, "BACKGROUND", -1, -1)
    local function H(t, y) local f = Font(d, 11, P.acc); f:SetPoint("TOPLEFT", 14, y); f:SetText(t); return f end
    d.hObj = H("목표", -10)
    d.obj = Font(d, 11.5, P.tx); d.obj:SetPoint("TOPLEFT", d.hObj, "BOTTOMLEFT", 0, -3); d.obj:SetPoint("RIGHT", -14, 0)
    d.obj:SetJustifyH("LEFT"); d.obj:SetSpacing(2)
    d.hWay = H("가는 길", 0)
    d.way = Font(d, 11.5, { 1, 0.89, 0.92 }); d.way:SetPoint("TOPLEFT", d.hWay, "BOTTOMLEFT", 0, -3); d.way:SetPoint("RIGHT", -14, 0); d.way:SetJustifyH("LEFT")
    d.hTxt = H("내용", 0)
    d.txt = Font(d, 11, { 0.85, 0.8, 0.78 }); d.txt:SetPoint("TOPLEFT", d.hTxt, "BOTTOMLEFT", 0, -3); d.txt:SetPoint("RIGHT", -14, 0)
    d.txt:SetJustifyH("LEFT"); d.txt:SetSpacing(2)   -- 내용은 끝까지 다 (전엔 3줄까지만)
    d.hRew = H("보상", 0)
    d.rew = Font(d, 11.5, { 1, 0.83, 0.42 }); d.rew:SetPoint("TOPLEFT", d.hRew, "BOTTOMLEFT", 0, -3); d.rew:SetJustifyH("LEFT")
    d.icons = {}
    for i = 1, 6 do
        local b = CreateFrame("Button", nil, d); b:SetSize(22, 22)
        b.t = b:CreateTexture(nil, "ARTWORK"); b.t:SetAllPoints(); b.t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b:SetScript("OnEnter", function(self)
            if not self.e then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            -- 템 링크가 있으면 그걸로 (퀘 목록 순서가 바뀌어도 맞아요) · 없으면 퀘를 다시 골라서
            if self.link then pcall(GameTooltip.SetHyperlink, GameTooltip, self.link)
            else
                local prev = GetQuestLogSelection and GetQuestLogSelection()
                pcall(function()
                    local idx = self.e.index
                    if self.e.id then
                        local r = (C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(self.e.id))
                            or (GetQuestLogIndexByID and GetQuestLogIndexByID(self.e.id))
                        if r and r > 0 then idx = r end
                    end
                    SelectQuestLogEntry(idx)
                    GameTooltip:SetQuestLogItem(self.kind == "choice" and "choice" or "reward", self.i, self.e.id)
                end)
                if prev and prev > 0 and SelectQuestLogEntry then pcall(SelectQuestLogEntry, prev) end
            end
            if self.name and GameTooltip:NumLines() == 0 then GameTooltip:SetText(self.name) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:Hide(); d.icons[i] = b
    end
    -- C안: 동그란 아이콘 단추 6개 + 아래 작은 이름 (지도 · 길 안내 · 길에 넣기 · 공유 · 링크 · 포기)
    local function Act(key, icon, label, tip, fn)
        local b = CreateFrame("Button", nil, d); b:SetSize(34, 34)
        b.o = b:CreateTexture(nil, "BACKGROUND", nil, 0); b.o:SetTexture(MEDIA .. "circle"); b.o:SetAllPoints()
        b.f = b:CreateTexture(nil, "BACKGROUND", nil, 1); b.f:SetTexture(MEDIA .. "circle"); b.f:SetPoint("TOPLEFT", 1.5, -1.5); b.f:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
        b.i = b:CreateTexture(nil, "ARTWORK"); b.i:SetSize(16, 16); b.i:SetPoint("CENTER")
        b.i:SetTexture(icon)
        local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetTexture(MEDIA .. "circle"); hl:SetAllPoints(); hl:SetVertexColor(1, 1, 1, 0.18); hl:SetBlendMode("ADD")
        b.l = Font(d, 10.5, { 0.8, 0.74, 0.72 }); b.l:SetPoint("TOP", b, "BOTTOM", 0, -3); b.l:SetText(label)
        b.key, b.tip = key, tip
        function b:Look(kind, on)
            -- kind: "pri" 분홍 · "warn" 빨간 테 · 나머지 어두운 동그라미
            if kind == "pri" then
                self.o:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1); self.f:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
                self.i:SetVertexColor(P.ink[1], P.ink[2], P.ink[3], 1)
            elseif kind == "warn" then
                self.o:SetVertexColor(0.42, 0.24, 0.26, 1); self.f:SetVertexColor(0.184, 0.141, 0.149, 1)
                self.i:SetVertexColor(0.91, 0.64, 0.66, 1)
            else
                self.o:SetVertexColor(0.29, 0.204, 0.22, 1); self.f:SetVertexColor(0.184, 0.141, 0.149, 1)
                self.i:SetVertexColor(0.92, 0.86, 0.84, 1)
            end
            self:SetAlpha(on == false and 0.4 or 1); self.l:SetAlpha(on == false and 0.4 or 1)
        end
        b:SetScript("OnClick", function() if d.e then fn(d.e, b) end end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP"); ns.T.Set(GameTooltip, self.tipT or label)
            ns.T.Add(GameTooltip, self.tip, 0.85, 0.85, 0.85, true); GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return b
    end
    d.acts = {
        Act("map", MEDIA .. "hb_map", "지도", "큰 지도를 이 퀘 지역으로 열고 퀘 자리에 분홍 고리를 보여줘요", function(e)
            if _G.LeelQuestMapTo then board:Hide(); _G.LeelQuestMapTo(e) end
        end),
        Act("guide", FLM_ICONS .. "nav_carrot", "길 안내", "추적창 당근이 이 퀘를 먼저 가리켜요 (길 맨 앞으로)", function(e)
            if e.failed or not e.id then return end
            CDB.mode = "manual"; Sel()[e.id] = true
            CDB.route = BuildOrder()
            for i, id in ipairs(CDB.route) do if id == e.id then table.remove(CDB.route, i) break end end
            table.insert(CDB.route, 1, e.id); CDB.total = #CDB.route
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID, e.id) end
            local trk = _G.ForgLevelingFrame; if trk then trk:Show() end
            RefreshTracker(); RefreshBoard()
            Print("길 안내: " .. e.title .. " 부터 가요")
        end),
        Act("add", MEDIA .. "ci_plus", "길에 넣기", "네모 체크와 같아요 (직접 고르기로 바뀌어요)", function(e)
            if e.failed or not e.id then return end
            CDB.mode = "manual"; Sel()[e.id] = not Sel()[e.id] or nil
            if board.Rebuild then board.Rebuild() else RefreshBoard(); RefreshTracker() end
        end),
        Act("share", MEDIA .. "hb_share", "공유", "파티원에게 이 퀘를 나눠 줘요", function(e) ShareQuest(e) end),
        Act("link", MEDIA .. "ci_chat", "링크", "채팅 입력 칸에 퀘스트 링크를 넣어요", function(e)
            local link
            if e.id and GetQuestLink then local ok, l = pcall(GetQuestLink, e.id); if ok then link = l end end
            if not link and e.index and GetQuestLink then local ok, l = pcall(GetQuestLink, e.index); if ok then link = l end end
            if not link then Print("이 퀘는 링크를 만들 수 없어요") return end
            if not (ChatEdit_InsertLink and ChatEdit_InsertLink(link)) then
                if ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
            end
        end),
        Act("abandon", MEDIA .. "hb_x", "포기", "퀘를 포기해요 (확인 창이 한 번 떠요)", function(e) LeelAbandon(e) end),
    }
    board.det = d
    return d
end
PaintDetail = function(d, e, w)
    d.e = e
    d:SetWidth(w)
    -- 목표
    local lines = {}
    for _, o in ipairs(e.objs) do
        local t = (o.have and o.need) and ("%s  %d/%d"):format(o.text, o.have, o.need) or o.text
        lines[#lines + 1] = o.done and ("|cff8fdc9b(완료) " .. t .. "|r") or ("· " .. t)
    end
    if #lines == 0 then lines[1] = e.done and "|cff8fdc9b완료 · 반납하러 가요|r" or "· (목표 정보 없음)" end
    d.objRest, d.timeExp = table.concat(lines, "\n"), e.timeExp   -- 다 해도 반납까지 시간이 흘러요
    if d.timeExp then
        d.obj:SetText(ns.LQTimeLeftText(d.timeExp) .. "\n" .. d.objRest)
        if not d.timeTick then
            d.timeTick = 0
            d:HookScript("OnUpdate", function(self, el)
                if not self.timeExp then return end
                self.timeTick = self.timeTick + el
                if self.timeTick < 1 then return end
                self.timeTick = 0
                self.obj:SetText(ns.LQTimeLeftText(self.timeExp) .. "\n" .. (self.objRest or ""))
            end)
        end
    else
        d.obj:SetText(d.objRest)
    end
    -- 가는 길
    local z = ZoneKey(e)
    local way = z
    local here = MapName(PlayerMap())
    if z == here then way = "지금 있는 곳 · " .. z end
    if C_QuestLog and C_QuestLog.GetNextWaypointText and e.id then
        local ok, t = pcall(C_QuestLog.GetNextWaypointText, e.id)
        if ok and type(t) == "string" and t ~= "" then way = z .. " · " .. t end
    end
    d.way:SetText(way)
    -- 내용 · 보상
    local desc, money, rewards = QuestDetailText(e)
    if desc == false then desc = "|cff9a8a86(이 퀘 내용을 못 불러왔어요 · 게임 퀘스트 창에서 한 번 눌러 보면 돼요)|r"
    elseif desc then
        desc = desc:gsub("^%s+", ""):gsub("\n%s*\n", "\n")   -- 앞 빈 줄 때문에 글이 아래로 밀리던 것
        -- 할 일 강조: 목표 글(고대의 알) 통째로 + 낱말(맹독 · 정령 · 협곡 …)을 글 안에서 진한 분홍으로
        local COL = "|cffff8fab"
        local words, seen = {}, {}
        local STOP = { ["처치"] = 1, ["발견"] = 1, ["획득"] = 1, ["수집"] = 1, ["모으기"] = 1, ["찾기"] = 1, ["조사"] = 1,
            ["사용"] = 1, ["전달"] = 1, ["탐험"] = 1, ["완료"] = 1, ["대화"] = 1, ["slain"] = 1, ["found"] = 1,
            ["collected"] = 1, ["killed"] = 1, ["the"] = 1, ["of"] = 1 }
        local JOSA = { "에서", "으로", "의", "을", "를", "이", "가", "은", "는", "에", "와", "과", "로" }
        local function U(x) return (utf8 and utf8.len and utf8.len(x)) or #x end
        local function Add(wd)
            if wd ~= "" and not seen[wd] then seen[wd] = true; words[#words + 1] = wd end
        end
        for _, o in ipairs(e.objs or {}) do
            local t = tostring(o.text or ""):gsub("[%d/:%(%)%[%]]", " "):gsub("^%s+", ""):gsub("%s+$", "")
            if U(t) >= 2 then Add(t) end   -- 목표 글 통째로
            for w0 in t:gmatch("%S+") do
                local wd = w0
                if (wd:byte(1) or 0) >= 128 then
                    for _, j in ipairs(JOSA) do   -- 끝에 붙은 조사 떼기 (고대의 → 고대)
                        if U(wd) > U(j) + 1 and wd:sub(-#j) == j then wd = wd:sub(1, -#j - 1); break end
                    end
                end
                local n = U(wd)
                if not STOP[wd] and not STOP[wd:lower()] and (((wd:byte(1) or 0) >= 128 and n >= 2) or n >= 4) then Add(wd) end
            end
        end
        table.sort(words, function(a, b) return #a > #b end)
        -- 이미 칠한 곳은 건너뛰고 나머지만 칠해요 (겹쳐 칠하면 색이 끊겨요)
        local function HL(str, pat)
            local out, pos = {}, 1
            while true do
                local a, b = str:find("|c%x%x%x%x%x%x%x%x.-|r", pos)
                local seg = a and str:sub(pos, a - 1) or str:sub(pos)
                out[#out + 1] = (seg:gsub(pat, COL .. "%0|r"))
                if not a then break end
                out[#out + 1] = str:sub(a, b); pos = b + 1
            end
            return table.concat(out)
        end
        for _, wd in ipairs(words) do
            desc = HL(desc, (wd:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")))
        end
    end
    d.txt:SetText(desc and desc ~= "" and desc or "(내용 없음)")
    local rw = {}
    if e.xp and e.xp > 0 then rw[#rw + 1] = "경험치 " .. (BreakUpLargeNumbers and BreakUpLargeNumbers(e.xp) or e.xp) end
    if money and money > 0 and GetCoinTextureString then rw[#rw + 1] = GetCoinTextureString(money) end
    d.rew:SetText(#rw > 0 and table.concat(rw, "  ·  ") or "")
    local prevI
    for i, b in ipairs(d.icons) do
        local r = rewards and rewards[i]
        if r then
            b.e, b.kind, b.i, b.link, b.name = e, r.kind, r.i, r.link, r.name
            b.t:SetTexture(r.tex)
            b:ClearAllPoints()
            if prevI then b:SetPoint("LEFT", prevI, "RIGHT", 4, 0) else b:SetPoint("LEFT", d.rew, "RIGHT", #rw > 0 and 8 or 0, 0) end
            prevI = b; b:Show()
        else b:Hide() end
    end
    -- 세로 배치 (글 길이에 맞춰)
    local y = -10 - 14 - d.obj:GetStringHeight() - 8
    d.hWay:ClearAllPoints(); d.hWay:SetPoint("TOPLEFT", 14, y)
    y = y - 14 - d.way:GetStringHeight() - 8
    d.hTxt:ClearAllPoints(); d.hTxt:SetPoint("TOPLEFT", 14, y)
    -- 내용: 위에 붙여서 끝까지 (글자 칸 높이를 정해 줘야 가운데로 내려가지 않아요)
    d.txt:SetJustifyV("TOP")
    -- 폭을 먼저 딱 정해야 줄 수를 맞게 재요 (안 그러면 끝이 "…"로 잘려요)
    d.txt:ClearAllPoints(); d.txt:SetPoint("TOPLEFT", d.hTxt, "BOTTOMLEFT", 0, -3); d.txt:SetWidth(w - 28)
    d.txt:SetHeight(0)
    local th = (d.txt:GetStringHeight() or 14) + 4
    d.txt:SetHeight(th)
    y = y - 14 - th - 8
    d.hRew:ClearAllPoints(); d.hRew:SetPoint("TOPLEFT", 14, y)
    y = y - 14 - 24 - 10
    -- 단추 6개: 같은 간격으로 한 줄
    local n = #d.acts
    local step = (w - 28) / n
    local mapKnown = (e._src or "none") ~= "none" or ZoneKey(e) ~= nil
    local onRoute = e.id and Sel()[e.id]
    for i, b in ipairs(d.acts) do
        b:ClearAllPoints(); b:SetPoint("TOP", d, "TOPLEFT", 14 + step * (i - 0.5), y)
        if b.key == "map" then b:Look("pri", mapKnown)
        elseif b.key == "abandon" then b:Look("warn")
        elseif b.key == "add" then
            b.l:SetText(onRoute and "길에서 빼기" or "길에 넣기")
            b.i:SetTexture(MEDIA .. (onRoute and "rk_minus" or "ci_plus")); b.tipT = onRoute and "길에서 빼기" or "길에 넣기"
            b:Look(nil, not e.failed)
        elseif b.key == "guide" then b:Look(nil, not e.failed)
        else b:Look() end
    end
    y = y - 34 - 18 - 10
    d:SetHeight(math.max(160, -y))
end

end

local function PaintList()
    local items = BuildItems()
    board.items = items
    local w = board.list:GetWidth()
    local H = board.list:GetHeight()
    board.offset = math.max(0, math.min(board.offset or 0, #items - 1))
    local y, n = 0, 0
    local detShown = false
    for i = board.offset + 1, #items do
        local it = items[i]
        local h = it.sec and SEC_H or ROW_H
        if y + h > H then break end
        n = n + 1
        local r = Row(n)
        PaintRow(r, it, w - 6)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", board.list, "TOPLEFT", 0, -y)
        r:Show()
        y = y + h + 6
        -- 펼친 퀘면 바로 아래에 자세히 칸
        if it.e and it.e.id and board.expanded == it.e.id then
            local d = MakeDetail()
            PaintDetail(d, it.e, w - 6)
            d:ClearAllPoints(); d:SetPoint("TOPLEFT", board.list, "TOPLEFT", 0, -(y - 4))
            d:Show(); detShown = true
            y = y + d:GetHeight() + 4
        end
    end
    if board.det and not detShown then board.det:Hide() end
    for i = n + 1, #board.rows do board.rows[i]:Hide() end
    board.more:SetShown(board.offset + n < #items)
    local any = false
    for _, it in ipairs(items) do if it.e then any = true break end end
    board.empty:SetShown(not any)
end

----------------------------------------------------------------------
-- 지도 칸: 평소엔 지금 지역 지도 + 다른 지역 번호는 가장자리 표,
-- 이 지역 할 일이 끝나고 다음 번호가 다른 지역이면 넓은 지도로 가는 길, 그 지역에 들어서면 다시 지역 지도
----------------------------------------------------------------------
local zoneIdCache = {}
local function ZoneIdByName(name)
    if not name then return end
    local c = zoneIdCache[name]
    if c ~= nil then return c or nil end
    if D.maps and D.maps[name] then zoneIdCache[name] = D.maps[name]; return D.maps[name] end
    local found = false
    local ok, kids = pcall(C_Map.GetMapChildrenInfo, 947, Enum.UIMapType.Zone, true)
    for _, k in ipairs(ok and kids or {}) do
        if k.name == name then found = k.mapID; break end
    end
    zoneIdCache[name] = found
    return found or nil
end

-- 던전 · 공격대 안이면 그 이름 (아니면 nil)
local function DungeonName()
    local ok, inInst, itype = pcall(IsInInstance)
    if not (ok and inInst and (itype == "party" or itype == "raid")) then return end
    local ok2, name = pcall(GetInstanceInfo)
    if ok2 and name and name ~= "" then return name end
    return ZoneText()
end
-- 이 퀘가 지금 들어와 있는 던전 퀘인지
--   1) 이름 비교 (띄어쓰기 · 기호 무시, 한쪽이 다른 쪽을 품어도 같다고)
--   2) Questie 자료: 퀘의 지역 번호 == 지금 던전의 지역 번호 (게임 일지 묶음 이름이 던전 이름과 다를 때)
local DZ = { qz = {}, dz = {} }   -- 던전 판단 도우미 (지역 변수 수 제한 때문에 한 표에)
function DZ.Norm(s) return s and (s:gsub("[%s%p]", ""):lower()) or "" end
function DZ.Same(a, b)
    a, b = DZ.Norm(a), DZ.Norm(b)
    if a == "" or b == "" then return false end
    return a == b or (#a >= 6 and #b >= 6 and (a:find(b, 1, true) or b:find(a, 1, true))) and true or false
end
function DZ.Questie(mod)
    local QL = _G.QuestieLoader
    if not (QL and QL.ImportModule) then return end
    local ok, M = pcall(QL.ImportModule, QL, mod)
    if ok and type(M) == "table" then return M end
end
function DZ.QuestZone(id)
    if not id then return end
    if DZ.qz[id] ~= nil then return DZ.qz[id] or nil end
    local z
    local QDB = DZ.Questie("QuestieDB")
    if QDB and QDB.QueryQuestSingle then
        local ok, v = pcall(QDB.QueryQuestSingle, id, "zoneOrSort")
        if ok then z = tonumber(v) end
    end
    DZ.qz[id] = z or false
    return z
end
function DZ.Area()
    local ok, _, _, _, _, _, _, _, iid = pcall(GetInstanceInfo)
    if not (ok and iid) then return end
    local ZDB = DZ.Questie("ZoneDB")
    local a = ZDB and ZDB.instanceIdToAreaId and ZDB.instanceIdToAreaId[iid]
    return tonumber(a), ZDB
end
local function InThisDungeon(e, dn)
    dn = dn or DungeonName()
    if not (dn and e) then return false end
    if DZ.Same(e.zone, dn) or DZ.Same(ZoneKey(e), dn) then return true end
    local zs = DZ.QuestZone(e.id)
    if zs and zs > 0 then
        local area, ZDB = DZ.Area()
        if area then
            if zs == area then return true end
            if ZDB and ZDB.GetParentZoneId then
                local ok, p = pcall(ZDB.GetParentZoneId, ZDB, zs)
                if ok and p == area then return true end
            end
        end
    end
    return false
end
-- 던전 지도 번호: 내 위치가 안 잡히면 던전 이름으로 찾아요
local dunMapCache = {}
local function DungeonMap(dn)
    if not dn then return end
    if dunMapCache[dn] ~= nil then return dunMapCache[dn] or nil end
    local found = false
    for _, t in ipairs({ Enum.UIMapType.Dungeon, Enum.UIMapType.Micro, Enum.UIMapType.Orphan }) do
        local ok, kids = pcall(C_Map.GetMapChildrenInfo, 947, t, true)
        for _, k in ipairs(ok and kids or {}) do
            if k.name == dn then found = k.mapID; break end
        end
        if found then break end
    end
    dunMapCache[dn] = found
    return found or nil
end

-- 던전 지도 그림 (게임 안 Interface\\WorldMap 그림 경로 · 층마다 4 x 3 조각)
-- [인스턴스 번호] = { "폴더\\이름(층)", ... }  →  ..._1 ~ _12
local DUN_ART = {
    [33] = { "shadowfangkeep\\shadowfangkeep1", "shadowfangkeep\\shadowfangkeep2", "shadowfangkeep\\shadowfangkeep3", "shadowfangkeep\\shadowfangkeep4", "shadowfangkeep\\shadowfangkeep5", "shadowfangkeep\\shadowfangkeep6", "shadowfangkeep\\shadowfangkeep7" }, -- Shadowfang Keep
    [34] = { "thestockade\\thestockade1" }, -- Stormwind Stockade
    [36] = { "thedeadmines\\thedeadmines1", "thedeadmines\\thedeadmines2" }, -- Deadmines
    [43] = { "wailingcaverns\\wailingcaverns1" }, -- Wailing Caverns
    [47] = { "razorfenkraul\\razorfenkraul1" }, -- Razorfen Kraul
    [48] = { "blackfathomdeeps\\blackfathomdeeps1", "blackfathomdeeps\\blackfathomdeeps2", "blackfathomdeeps\\blackfathomdeeps3" }, -- Blackfathom Deeps
    [70] = { "uldaman\\uldaman1", "uldaman\\uldaman2" }, -- Uldaman
    [90] = { "gnomeregan\\gnomeregan1", "gnomeregan\\gnomeregan2", "gnomeregan\\gnomeregan3", "gnomeregan\\gnomeregan4" }, -- Gnomeregan
    [109] = { "thetempleofatalhakkar\\thetempleofatalhakkar1" }, -- Sunken Temple
    [129] = { "razorfendowns\\razorfendowns1" }, -- Razorfen Downs
    [189] = { "scarletmonastery\\scarletmonastery1", "scarletmonastery\\scarletmonastery2", "scarletmonastery\\scarletmonastery3", "scarletmonastery\\scarletmonastery4" }, -- Scarlet Monastery
    [229] = { "blackrockspire\\blackrockspire1", "blackrockspire\\blackrockspire2", "blackrockspire\\blackrockspire3", "blackrockspire\\blackrockspire4", "blackrockspire\\blackrockspire5", "blackrockspire\\blackrockspire6", "blackrockspire\\blackrockspire7" }, -- Blackrock Spire
    [230] = { "blackrockdepths\\blackrockdepths1", "blackrockdepths\\blackrockdepths2" }, -- Blackrock Depths
    [249] = { "onyxiaslair\\onyxiaslair1" }, -- Onyxia's Lair
    [289] = { "scholomance\\scholomance1", "scholomance\\scholomance2", "scholomance\\scholomance3", "scholomance\\scholomance4" }, -- Scholomance
    [329] = { "stratholme\\stratholme1", "stratholme\\stratholme2" }, -- Stratholme
    [349] = { "maraudon\\maraudon1", "maraudon\\maraudon2" }, -- Maraudon
    [389] = { "ragefire\\ragefire1" }, -- Ragefire Chasm
    [409] = { "moltencore\\moltencore1" }, -- Molten Core
    [429] = { "diremaul\\diremaul1", "diremaul\\diremaul2", "diremaul\\diremaul3", "diremaul\\diremaul4", "diremaul\\diremaul5", "diremaul\\diremaul6" }, -- Dire Maul
    [469] = { "blackwinglair\\blackwinglair1", "blackwinglair\\blackwinglair2", "blackwinglair\\blackwinglair3", "blackwinglair\\blackwinglair4" }, -- Blackwing Lair
    [531] = { "ahnqiraj\\ahnqiraj1", "ahnqiraj\\ahnqiraj2", "ahnqiraj\\ahnqiraj3" }, -- Ahn'Qiraj Temple
}

-- 던전 안: 게임 지도(C_Map)가 그림을 안 주면 던전 그림 파일을 직접 깔아요 (층은 지도를 누르면 넘김)
local function PaintDungeonArt(panel)
    local ok, _, _, _, _, _, _, _, iid = pcall(GetInstanceInfo)
    local floors = ok and iid and DUN_ART[iid]
    if not floors then return false end
    panel.dunFloor = panel.dunFloor or 1
    if panel.dunIid ~= iid then panel.dunIid = iid; panel.dunFloor = 1 end
    local f = ((panel.dunFloor - 1) % #floors) + 1
    local base = "Interface\\WorldMap\\" .. floors[f] .. "_"
    panel.tiles = panel.tiles or {}
    for _, t in ipairs(panel.tiles) do t:Hide() end
    for _, t in ipairs(panel.ov or {}) do t:Hide() end
    local W, H = panel:GetWidth(), panel:GetHeight()
    local sx, sy = W / 1002, H / 668          -- 그림 1024 x 768 중 쓰는 부분
    for i = 1, 12 do
        local t = panel.tiles[i]
        if not t then t = panel.art:CreateTexture(nil, "BACKGROUND", nil, 1); panel.tiles[i] = t end
        local c, r = (i - 1) % 4, math.floor((i - 1) / 4)
        t:SetTexture(base .. i)
        t:SetTexCoord(0, 1, 0, 1)
        t:SetSize(256 * sx, 256 * sy)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", panel.art, "TOPLEFT", c * 256 * sx, -r * 256 * sy)
        t:SetVertexColor(0.86, 0.82, 0.78, 1)
        t:Show()
    end
    panel.noArt:Hide()
    panel.dunFloors = #floors
    return true
end

local function ContinentOf(m)
    for _ = 1, 8 do
        local info = m and C_Map.GetMapInfo(m)
        if not info then return end
        if info.mapType == Enum.UIMapType.Continent then return m end
        m = info.parentMapID
    end
end

local function RectOn(m, cont)
    local ok, l, r, t, b = pcall(C_Map.GetMapRectOnMap, m, cont)
    if ok and l and r > l and b > t then return l, r, t, b end
end

-- 이 퀘가 지금 지역(m) 일인지
local function HereEntry(e, m)
    local x, y = QuestPos(e, m)
    if OnMap(x, y) then return true end
    local z = ZoneKey(e)
    return z == MapName(m) or (z == ZoneText() and not x)
end

-- 다른 지역 퀘가 지금 지역 지도에서 어느 쪽인지 (지도 %, 범위 밖일 수 있음)
local function OffMapPos(e, m)
    local x, y = QuestPos(e, m)
    if x then return x, y end
    local z = ZoneIdByName(ZoneKey(e))
    local cont = ContinentOf(m)
    if not (z and cont) then return end
    local zl, zr, zt, zb = RectOn(z, cont)
    local ml, mr, mt, mb = RectOn(m, cont)
    if not (zl and ml) then return end
    local cx, cy = (zl + zr) / 2, (zt + zb) / 2
    return (cx - ml) / (mr - ml) * 100, (cy - mt) / (mb - mt) * 100
end

local function EdgeChip(p, i)
    p.chips = p.chips or {}
    local c = p.chips[i]
    if not c then
        c = CreateFrame("Frame", nil, p.layer)
        c:SetSize(120, 22)
        c:SetFrameLevel(p.layer:GetFrameLevel() + 4)
        Plate(c, 11, { 0.13, 0.09, 0.085, 0.95 }, P.acc)
        c.disc = c:CreateTexture(nil, "ARTWORK"); c.disc:SetTexture(MEDIA .. "circle"); c.disc:SetSize(17, 17)
        c.disc:SetPoint("LEFT", 3, 0)
        c.n = Num(c, 11, P.ink); c.n:SetPoint("CENTER", c.disc, "CENTER", 0, 0); c.n:SetShadowColor(0, 0, 0, 0)
        c.t = Font(c, 11, P.tx); c.t:SetPoint("LEFT", c.disc, "RIGHT", 5, 0)
        p.chips[i] = c
    end
    return c
end

-- 넓은 지도 (대륙 그림 + 두 지역의 밝혀진 조각)
local function WideTiles(w, parent, files, li, x, y, wd, ht, sx, sy, x0, y0, overlay, sub, tint)
    local TW, TH = li.tileWidth or 256, li.tileHeight or 256
    local cols, rows = math.ceil(wd / TW), math.ceil(ht / TH)
    local function fs(px) local f = 16; while f < px do f = f * 2 end; return f end
    for j = 1, rows do
        local ph = (j < rows) and TH or (ht - (rows - 1) * TH)
        local fh = (j < rows or not overlay) and TH or fs(ph)
        for k = 1, cols do
            local f = files[(j - 1) * cols + k]
            local pw = (k < cols) and TW or (wd - (cols - 1) * TW)
            local fw = (k < cols or not overlay) and TW or fs(pw)
            if f and pw > 0 and ph > 0 then
                w.n = w.n + 1
                local t = w.tex[w.n]
                if not t then t = parent:CreateTexture(nil, "BACKGROUND"); w.tex[w.n] = t end
                t:SetDrawLayer("BACKGROUND", sub)
                t:SetTexture(f, nil, nil, "TRILINEAR")
                t:SetTexCoord(0, pw / fw, 0, ph / fh)
                t:SetSize(pw * sx, ph * sy)
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", parent, "TOPLEFT", x0 + (x + (k - 1) * TW) * sx, -(y0 + (y + (j - 1) * TH) * sy))
                t:SetVertexColor(tint, tint * 0.96, tint * 0.92, 1)
                t:Show()
            end
        end
    end
end

local function WideZone(w, zid, cont, K, ox, oy, tint)
    local ok, layers = pcall(C_Map.GetMapArtLayers, zid)
    local li = ok and layers and layers[1]
    local l, r, t, b = RectOn(zid, cont)
    if not (li and l) then return end
    local sx, sy = (r - l) * K.w / li.layerWidth, (b - t) * K.h / li.layerHeight
    local x0, y0 = ox + l * K.w, oy + t * K.h
    local done = {}
    local ok2, list = pcall(C_MapExplorationInfo.GetExploredMapTextures, zid)
    for _, info in ipairs(ok2 and list or {}) do
        done[info.textureWidth .. ":" .. info.textureHeight .. ":" .. info.offsetX .. ":" .. info.offsetY] = true
        if not info.isShownByMouseOver then
            WideTiles(w, w.art, info.fileDataIDs or {}, li, info.offsetX, info.offsetY, info.textureWidth, info.textureHeight, sx, sy, x0, y0, true, 2, tint)
        end
    end
    local okA, artID = pcall(C_Map.GetMapArtID, zid)
    local zone = ns.reveal and okA and artID and ns.reveal[artID]
    for key, ids in pairs(zone or {}) do
        if not done[key] then
            local wd, ht, x, y = strsplit(":", key)
            local files = {}
            for id in ids:gmatch("%d+") do files[#files + 1] = tonumber(id) end
            WideTiles(w, w.art, files, li, tonumber(x), tonumber(y), tonumber(wd), tonumber(ht), sx, sy, x0, y0, true, 1, tint * 0.85)
        end
    end
end

local DIRS = { "동", "남동", "남", "남서", "서", "북서", "북", "북동" }
local function DirText(dx, dy)   -- 지도 위 (오른쪽 +x, 아래 +y)
    local a = math.atan2(dy, dx)
    local i = math.floor((a / (math.pi / 4)) + 0.5) % 8
    return ns.T(DIRS[i + 1])
end

local function Banner(p)
    if p.ban then return p.ban end
    local b = CreateFrame("Frame", nil, p)
    b:SetHeight(26)
    b:SetPoint("TOPLEFT", 8, -8); b:SetPoint("TOPRIGHT", -8, -8)
    b:SetFrameLevel(p:GetFrameLevel() + 12)
    b.fill, b.edge = Plate(b, 12, { 0.13, 0.09, 0.085, 0.95 }, P.acc)
    b.head = Font(b, 12, P.acc); b.head:SetPoint("LEFT", 10, 0)
    b.text = Font(b, 12, P.tx); b.text:SetPoint("LEFT", b.head, "RIGHT", 6, 0)
    b.right = Font(b, 11, DIM); b.right:SetPoint("RIGHT", -10, 0)
    p.ban = b
    return b
end

local function ShowBanner(p, kind, head, text, right)
    local b = Banner(p)
    local c = kind == "arrive" and { 0.62, 0.85, 0.6 } or P.acc
    if b.edge and b.edge.SetColor then b.edge:SetColor(c) end
    b.head:SetTextColor(c[1], c[2], c[3])
    b.head:SetText(head); b.text:SetText(text or ""); b.right:SetText(right or "")
    b:Show()
end

local function PaintWide(p, m, order, target, zid, from)
    local cont = ContinentOf(m)
    local okL, layers = pcall(C_Map.GetMapArtLayers, cont or 0)
    local li = okL and layers and layers[1]
    if not (cont and li) then return false end
    local zl, zr, zt, zb = RectOn(zid, cont)
    if not zl then return false end
    local okP, pos = pcall(C_Map.GetPlayerMapPosition, cont, "player")
    local ux, uy
    if okP and pos then ux, uy = pos:GetXY() end
    if not ux or (ux == 0 and uy == 0) then
        local ml, mr, mt, mb = RectOn(m, cont)
        if not ml then return false end
        ux, uy = (ml + mr) / 2, (mt + mb) / 2
    end
    -- 목표 자리: 다음 지역 첫 퀘 (모르면 지역 가운데)
    local tx, ty = QuestPos(target, zid)
    if tx and OnMap(tx, ty) then
        tx, ty = zl + tx / 100 * (zr - zl), zt + ty / 100 * (zb - zt)
    else
        tx, ty = (zl + zr) / 2, (zt + zb) / 2
    end
    -- 보이는 범위: 내 자리 + 다음 지역, 여유 두고 칸 비율에 맞춤
    local W, H = p:GetWidth(), p:GetHeight()
    local K = { w = li.layerWidth, h = li.layerHeight }
    local bl, br = math.min(ux, zl), math.max(ux, zr)
    local bt, bb = math.min(uy, zt), math.max(uy, zb)
    local bw, bh = (br - bl) * K.w, (bb - bt) * K.h
    local s = math.min(W / (bw * 1.25), (H - 30) / (bh * 1.25))
    local cxp, cyp = (bl + br) / 2 * K.w, (bt + bb) / 2 * K.h
    local ox, oy = W / 2 - cxp * s, (H + 26) / 2 - cyp * s
    local w = p.wide
    if not w then
        w = CreateFrame("Frame", nil, p); w:SetAllPoints()
        w:SetFrameLevel(p.art:GetFrameLevel())
        w.art = CreateFrame("Frame", nil, w); w.art:SetAllPoints()
        w.tex, w.n = {}, 0
        w.top = CreateFrame("Frame", nil, w); w.top:SetAllPoints(); w.top:SetFrameLevel(w:GetFrameLevel() + 3)
        w.zoneFill = w.top:CreateTexture(nil, "BACKGROUND"); w.zoneFill:SetTexture(WHITE)
        w.lines = {}
        for i = 1, 4 do w.lines[i] = w.top:CreateTexture(nil, "BORDER"); w.lines[i]:SetTexture(WHITE) end
        w.name = Font(w.top, 13, P.tx); w.name:SetShadowColor(0, 0, 0, 1)
        w.from = Font(w.top, 11, DIM); w.from:SetShadowColor(0, 0, 0, 1)
        w.me = w.top:CreateTexture(nil, "OVERLAY", nil, 3)
        w.me:SetTexture("Interface\\MINIMAP\\MinimapArrow"); w.me:SetSize(22, 22)
        w.mk = MapMark(p, 1)   -- (번호 원 하나를 빌려 씀: 지역 지도 번호는 이때 다 숨김)
        w.dots = {}
        p.wide = w
    end
    local key = cont .. ":" .. zid .. ":" .. m .. ":" .. math.floor(s * 50) .. ":" .. math.floor(ox / 8) .. ":" .. math.floor(oy / 8)
    if w.key ~= key then
        w.key = key
        w.n = 0
        local okF, files = pcall(C_Map.GetMapArtLayerTextures, cont, 1)
        if okF and files then WideTiles(w, w.art, files, li, 0, 0, li.layerWidth, li.layerHeight, s, s, ox, oy, false, 0, 0.5) end
        WideZone(w, m, cont, { w = K.w * s, h = K.h * s }, ox, oy, 0.6)
        WideZone(w, zid, cont, { w = K.w * s, h = K.h * s }, ox, oy, 1.05)
        for i = w.n + 1, #w.tex do w.tex[i]:Hide() end
        -- 다음 지역: 테 대신 그 지역만 밝게 + 이름 알약 (지역 위쪽, 띠 아래로)
        w.zoneFill:Hide()
        for _, t in ipairs(w.lines) do t:Hide() end
        local x1, y1, x2 = ox + zl * K.w * s, oy + zt * K.h * s, ox + zr * K.w * s
        if not w.pill then
            w.pill = CreateFrame("Frame", nil, w.top); w.pill:SetHeight(20)
            w.pill:SetFrameLevel(w.top:GetFrameLevel() + 3)
            Plate(w.pill, 10, { 0.13, 0.09, 0.085, 0.92 }, P.acc)
            w.name:SetParent(w.pill); w.name:ClearAllPoints(); w.name:SetPoint("CENTER", 0, 0)
        end
        w.name:SetText(MapName(zid) or "")
        w.pill:SetWidth(w.name:GetStringWidth() + 20)
        local py = math.max(44, math.min(H - 14, y1 + 2))
        local px = math.max(w.pill:GetWidth() / 2 + 6, math.min(W - w.pill:GetWidth() / 2 - 6, (x1 + x2) / 2))
        w.pill:ClearAllPoints(); w.pill:SetPoint("CENTER", w.top, "TOPLEFT", px, -py)
        w.pillXY = { px, py }
        -- 지금 지역 이름 (작게, 내 화살표 아래)
        w.from:SetText("지금 · " .. (MapName(m) or ""))
    end
    -- 내 자리 · 목표 · 점선 (매번)
    local mx, my = ox + ux * K.w * s, oy + uy * K.h * s
    local gx, gy = ox + tx * K.w * s, oy + ty * K.h * s
    w.me:ClearAllPoints(); w.me:SetPoint("CENTER", w.top, "TOPLEFT", mx, -my)
    w.from:ClearAllPoints(); w.from:SetPoint("TOP", w.top, "TOPLEFT", math.max(40, math.min(W - 40, mx)), -(my + 12)); w.from:Show()
    if GetPlayerFacing then local okF, f = pcall(GetPlayerFacing); if okF and f and not (issecretvalue and issecretvalue(f)) then w.me:SetRotation(f) end end
    local mk = w.mk
    mk:SetParent(w.top); mk:SetFrameLevel(w.top:GetFrameLevel() + 2)
    mk.disc:SetVertexColor(target.done and 0.945 or P.acc[1], target.done and 0.851 or P.acc[2], target.done and 0.541 or P.acc[3], 1)
    mk.glow:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 0.3)
    mk.n:SetText(from)
    mk:ClearAllPoints(); mk:SetPoint("CENTER", w.top, "TOPLEFT", gx, -gy); mk:Show()
    local len = math.sqrt((gx - mx) ^ 2 + (gy - my) ^ 2)
    local cnt = math.min(80, math.floor(len / 9))
    for j = 1, cnt - 1 do
        local d = w.dots[j]
        if not d then
            d = w.top:CreateTexture(nil, "ARTWORK"); d:SetTexture(MEDIA .. "circle"); d:SetSize(5, 5)
            d:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 0.95); w.dots[j] = d
        end
        local t = j / cnt
        d:ClearAllPoints(); d:SetPoint("CENTER", w.top, "TOPLEFT", mx + (gx - mx) * t, -(my + (gy - my) * t)); d:Show()
    end
    for j = math.max(cnt, 1), #w.dots do w.dots[j]:Hide() end
    -- 띠: 다음 지역 · 번호 범위 · 거리 · 방향
    local last = from
    for i = from + 1, #order do
        if ZoneKey(order[i]) == ZoneKey(target) then last = i else break end
    end
    local dist
    local ok1, _, a = pcall(C_Map.GetWorldPosFromMapPos, cont, CreateVector2D(ux, uy))
    local ok2, _, b = pcall(C_Map.GetWorldPosFromMapPos, cont, CreateVector2D(tx, ty))
    if ok1 and ok2 and a and b then
        local d = math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
        dist = d >= 1000 and ns.T("약 %.1fkm"):format(d / 1000) or ns.T("약 %dm"):format(d)
    end
    ShowBanner(p, "next", "다음 지역", ns.T("%s · %s번"):format(MapName(zid) or ZoneKey(target), last > from and (from .. "~" .. last) or tostring(from)),
        (dist and (dist .. " · ") or "") .. DirText(gx - mx, gy - my) .. (ns.T.EN() and "" or "쪽"))
    w:Show()
    return true
end

local function PaintMap()
    local p = board.map
    local m = PlayerMap()
    local order = (CDB.route and #CDB.route > 0) and Route() or nil
    if not order then
        order = {}
        for _, id in ipairs(BuildOrder()) do if byId[id] then order[#order + 1] = byId[id] end end
    end
    -- 던전 안: 던전 지도(내 위치가 안 잡히면 이름으로 찾아서) + 그 던전 퀘만, 넓은 지도는 안 써요
    local dn = DungeonName()
    if dn then
        local hasArt = false
        if m then
            local ok, files = pcall(C_Map.GetMapArtLayerTextures, m, 1)
            hasArt = ok and files and #files > 0
        end
        if not hasArt then m = DungeonMap(dn) or m end
        local only = {}
        for _, e in ipairs(order) do if InThisDungeon(e, dn) then only[#only + 1] = e end end
        if #only > 0 then order = only end
    end

    -- 넓은 지도: 다음 번호가 다른 지역이고, 이 지역에 남은 게 없을 때
    local first = order[1]
    local wideOn = false
    if m and first and not dn and not HereEntry(first, m) then
        local zid = ZoneIdByName(ZoneKey(first))
        if zid and zid ~= m then
            for _, mk in ipairs(p.marks) do mk:Hide() end
            for _, d in ipairs(p.dots) do d:Hide() end
            for _, c in ipairs(p.chips or {}) do c:Hide() end
            p.me:Hide()
            wideOn = PaintWide(p, m, order, first, zid, 1)
            if wideOn then
                p.art:Hide()
                p.wideTarget = zid
            end
        end
    end
    if wideOn then return order end
    if p.wide then
        p.wide:Hide()
        if p.wide.mk then p.wide.mk:SetParent(p.layer); p.wide.mk:SetFrameLevel(p.layer:GetFrameLevel() + 2) end
    end
    p.art:Show()
    -- 넘어가던 지역에 들어섰으면 "도착!" 띠 3초
    if p.wideTarget then
        if p.wideTarget == m then
            local left = 0
            for _, e in ipairs(order) do if HereEntry(e, m) then left = left + 1 end end
            ShowBanner(p, "arrive", "도착!", ns.T("%s · 남은 %d"):format(MapName(m) or "", left), "")
            p.arriveUntil = GetTime() + 3
        end
        p.wideTarget = nil
    end
    if p.ban and p.ban:IsShown() and not (p.arriveUntil and GetTime() < p.arriveUntil) then p.ban:Hide() end

    if dn then
        if p.mapID ~= m or not p.dunArt then
            p.mapID = m; PaintMapArt(p, m)
            p.dunArt = p.noArt:IsShown() and PaintDungeonArt(p) or false
        end
        if p.dunArt and (p.dunFloors or 1) > 1 then
            p.floorBtn.fs:SetText(ns.T("%d / %d층 ▸"):format(((p.dunFloor or 1) - 1) % p.dunFloors + 1, p.dunFloors))
            p.floorBtn:SetWidth(p.floorBtn.fs:GetStringWidth() + 20)
            p.floorBtn:Show()
        else
            p.floorBtn:Hide()
        end
    else
        if p.dunArt then p.dunArt = nil; p.mapID = nil end
        if p.floorBtn then p.floorBtn:Hide() end
        if p.mapID ~= m then p.mapID = m; PaintMapArt(p, m) end
    end
    local px, py = PlayerXY(m)
    if px then
        p.me:ClearAllPoints(); p.me:SetPoint("CENTER", p.layer, "TOPLEFT", MapPoint(p, px, py))
        if GetPlayerFacing then local f = GetPlayerFacing(); if f then p.me:SetRotation(f) end end
        p.me:Show()
    else p.me:Hide() end
    local pts = { px and { px, py } or nil }
    if not pts[1] then pts = {} end
    local n, nc = 0, 0
    local W, H = p:GetWidth(), p:GetHeight()
    local chipBy = {}       -- 지역 이름 → 표 (같은 지역은 표 하나, 첫 번호)
    for i, e in ipairs(order) do
        local x, y = QuestPos(e, m)
        if OnMap(x, y) then
            n = n + 1
            local mk = MapMark(p, n)
            mk:SetParent(p.layer)
            mk.disc:SetVertexColor(e.done and 0.945 or P.acc[1], e.done and 0.851 or P.acc[2], e.done and 0.541 or P.acc[3], 1)
            mk.glow:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 0.3)
            mk.n:SetText(i)
            -- 같은 자리에 겹치면 살짝 옆으로
            local ox, oy = MapPoint(p, x, y)
            for _, q in ipairs(pts) do
                local qx, qy = MapPoint(p, q[1], q[2])
                if math.abs(qx - ox) < 14 and math.abs(qy - oy) < 14 and q.mark then ox = ox + 16 end
            end
            mk:ClearAllPoints(); mk:SetPoint("CENTER", p.layer, "TOPLEFT", ox, oy); mk:Show()
            pts[#pts + 1] = { x, y, mark = true }
        elseif not HereEntry(e, m) and nc < 3 then
            -- 다른 지역: 가장자리 표 (지역마다 하나)
            local zk = ZoneKey(e)
            if not chipBy[zk] then
                local ex, ey = OffMapPos(e, m)
                nc = nc + 1
                local c = EdgeChip(p, nc)
                c.disc:SetVertexColor(e.done and 0.945 or P.acc[1], e.done and 0.851 or P.acc[2], e.done and 0.541 or P.acc[3], 1)
                c.n:SetText(i)
                c.t:SetText(zk .. " →")
                local cw = c.t:GetStringWidth() + 34
                c:SetWidth(cw)
                local cx, cy
                if ex then
                    -- 지도 가운데에서 그 방향으로, 칸 가장자리에 붙임
                    local dx, dy = ex / 100 * W - W / 2, ey / 100 * H - H / 2
                    local kx = math.abs(dx) > 0.01 and (W / 2 - cw / 2 - 6) / math.abs(dx) or math.huge
                    local ky = math.abs(dy) > 0.01 and (H / 2 - 17) / math.abs(dy) or math.huge
                    local k = math.min(kx, ky, 1)
                    cx, cy = W / 2 + dx * k, H / 2 + dy * k
                else
                    cx, cy = W - cw / 2 - 6, 30 + (nc - 1) * 28
                end
                for _, o in pairs(chipBy) do
                    if math.abs(o[2] - cy) < 24 and math.abs(o[1] - cx) < cw then cy = cy + 26 end
                end
                c:ClearAllPoints(); c:SetPoint("CENTER", p.layer, "TOPLEFT", cx, -cy); c:Show()
                chipBy[zk] = { cx, cy }
                pts[#pts + 1] = { cx / W * 100, cy / H * 100 }
            end
        end
    end
    for i = n + 1, #p.marks do p.marks[i]:Hide() end
    for i = nc + 1, #(p.chips or {}) do p.chips[i]:Hide() end
    MapDots(p, pts)
    return order
end

local function PaintSummary(order)
    local cnt, mins, xp, unknownXP = #order, 0, 0, false
    local names = {}
    for i, e in ipairs(order) do
        mins = mins + (e.done and 2 or 6)
        if e.xp then xp = xp + e.xp else unknownXP = true end
        local warnTag = ""
        if not e.done then
            if e.tag then warnTag = " |cffff8f8f[" .. (TAG_NAME[e.tag] or "정예") .. "]|r"
            elseif e.group and e.group > 1 then warnTag = " |cffff8f8f[파티]|r" end
        end
        if i <= 6 then names[#names + 1] = ("|cfff2b3c2%d|r %s"):format(i, e.done and ("반납 " .. e.title) or e.title) .. warnTag end
    end
    if #order > 6 then
        -- 맨 끝이 정예 · 던전이면 그것까지 보여 줘요 (뒤로 보낸 걸 알 수 있게)
        local last = order[#order]
        if last and not last.done and (last.tag or (last.group and last.group > 1)) and #order > 7 then
            names[#names + 1] = "…"
            names[#names + 1] = ("|cfff2b3c2%d|r %s |cffff8f8f[%s]|r"):format(#order, last.title, last.tag and (TAG_NAME[last.tag] or "정예") or "파티")
        else
            names[#names + 1] = ("… +%d"):format(#order - 6)
        end
    end
    board.sCount:SetText(cnt .. "개")
    -- 조심할 퀘: 정예 · 던전 · 공격대 · 파티, 그리고 내 레벨보다 3 이상 높은 퀘 (아직 안 한 것만)
    local warn, kinds, party = {}, {}, false
    for _, e in ipairs(order) do
        if not e.done then
            local why
            if e.tag then why = TAG_NAME[e.tag] or "정예"; party = true
            elseif e.group and e.group > 1 then why = "파티"; party = true
            else
                local _, k = Diff(e)
                if k == "hard" then why = "어려움" end
            end
            if why then
                warn[#warn + 1] = { e = e, why = why }
                kinds[why] = (kinds[why] or 0) + 1
            end
        end
    end
    board.warnList, board.warnParty = warn, party
    if cnt == 0 then
        board.sTime:SetText("-"); board.sTime:SetTextColor(P.tx[1], P.tx[2], P.tx[3]); board.sWarnSub:SetText("")
    elseif #warn == 0 then
        board.sTime:SetText("없음"); board.sTime:SetTextColor(0.62, 0.88, 0.56)
        board.sWarnSub:SetText("혼자 해도 돼요")
    else
        local parts = {}
        for _, k in ipairs({ "정예", "던전", "공격대", "파티", "어려움" }) do
            if kinds[k] then parts[#parts + 1] = k .. " " .. kinds[k] end
        end
        board.sTime:SetText(parts[1]); board.sTime:SetTextColor(1, 0.56, 0.56)
        local rest = {}
        for i = 2, #parts do rest[#rest + 1] = parts[i] end
        if party then
            -- 파티라서 길에 넣었으면 "파티라 같이", 아니면 "길 맨 뒤"
            local allIn = true
            for _, w in ipairs(warn) do if (w.e.tag or (w.e.group and w.e.group > 1)) and not (ns.LQPartyHardOK and ns.LQPartyHardOK(w.e)) then allIn = false end end
            rest[#rest + 1] = allIn and "파티라 같이 가요" or "길 맨 뒤"
        end
        board.sWarnSub:SetText(#rest > 0 and table.concat(rest, " · ") or "조심해서 가요")
    end
    board.sXP:SetText(xp > 0 and ("+" .. (BreakUpLargeNumbers and BreakUpLargeNumbers(xp) or xp) .. (unknownXP and "+" or "")) or "-")
    local lv = UnitLevel("player") or 1
    local cur, max = UnitXP("player") or 0, UnitXPMax("player") or 1
    if xp > 0 and max > 0 then
        local after = lv + (cur + xp) / max
        board.sLv:SetText(("%d → %.1f"):format(lv, after))
    else board.sLv:SetText(tostring(lv)) end
    local emptyMsg = (CDB.mode == "off") and "|cffffb0b0길이 꺼져 있어요.|r\n위의 |cfff2b3c2토끼 자동|r이나 |cfff2b3c2직접 고르기|r를 누르면 다시 짜요."
        or "왼쪽에서 하고 싶은 퀘의 네모를 눌러 골라요. 길은 저절로 짜여요."
    -- 길 순서: 번호 동그라미 + 퀘 이름 + 작은 설명 (세로 목록, 5줄까지)
    do
        local sum = board.sum
        board.oRows = board.oRows or {}
        local MAXR = 5
        for i = 1, MAXR do
            local r = board.oRows[i]
            if not r then
                r = CreateFrame("Frame", nil, sum); r:SetSize(360, 20)
                r:SetPoint("TOPLEFT", sum, "TOPLEFT", 14, -68 - (i - 1) * 22)
                r.c = r:CreateTexture(nil, "ARTWORK"); r.c:SetTexture(MEDIA .. "circle"); r.c:SetSize(18, 18); r.c:SetPoint("LEFT", 0, 0)
                r.n = Num(r, 12, P.ink); r.n:SetPoint("CENTER", r.c, "CENTER", 0, 0); r.n:SetShadowColor(0, 0, 0, 0)
                r.t = Font(r, 12.5, P.tx); r.t:SetPoint("LEFT", r.c, "RIGHT", 8, 0); r.t:SetJustifyH("LEFT"); r.t:SetWordWrap(false)
                r.s = Font(r, 10.5, DIM); r.s:SetPoint("LEFT", r.t, "RIGHT", 7, 0); r.s:SetJustifyH("LEFT"); r.s:SetWordWrap(false)
                board.oRows[i] = r
            end
            local e = order[i]
            if e then
                local done = e.done
                local c = done and { 0.945, 0.851, 0.541 } or P.acc
                r.c:SetVertexColor(c[1], c[2], c[3], 1)
                r.n:SetText(i)
                r.t:SetText(done and ("반납 · " .. e.title) or e.title)
                r.t:SetWidth(0)
                local tw = r.t:GetStringWidth()
                if tw > 250 then r.t:SetWidth(250); tw = 250 end
                local sub = ""
                if not done and e.tag then sub = "|cffff8f8f" .. (TAG_NAME[e.tag] or "정예") .. "|r"
                elseif not done and e.group and e.group > 1 then sub = "|cffff8f8f파티|r"
                elseif done then local npc = TurnNpc(e); if npc then sub = npc end
                else local z = ZoneKey(e); if z and z ~= (MapName(PlayerMap()) or ZoneText()) then sub = z end end
                if i == MAXR and #order > MAXR then sub = (sub ~= "" and (sub .. " · ") or "") .. ns.T("… 외 %d개"):format(#order - MAXR) end
                r.s:SetText(sub)
                r:Show()
            else
                r:Hide()
            end
        end
        board.order:SetText(#order > 0 and "" or emptyMsg)
    end
    if board.PaintSeg then board.PaintSeg() end
end

local function PaintHead()
    local m = PlayerMap()
    board.title:SetText((MapName(m) or ZoneText()) .. " · Leel Quest")
    local nlog = #log
    local max = (C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept and C_QuestLog.GetMaxNumQuestsCanAccept()) or MAX_QUESTLOG_QUESTS or 20
    board.cLv:Set("내 레벨 " .. (UnitLevel("player") or 1), "grey")
    board.cLog:Set(ns.T("내 퀘스트 %d / %d"):format(nlog, max), "grey")
    for _, f in ipairs(board.filters) do f:Paint() end
end

-- 왼쪽 지역 줄
local function ZoneBtn(i)
    local b = board.zbtn[i]
    if b then return b end
    b = CreateFrame("Button", nil, board.zones)
    b:SetHeight(26)
    b.bg = RR(b, 9, P.acc, "BACKGROUND", 0, 0)
    b.dot = b:CreateTexture(nil, "ARTWORK"); b.dot:SetTexture(MEDIA .. "circle"); b.dot:SetSize(7, 7); b.dot:SetPoint("LEFT", 9, 0)
    b.pin = b:CreateTexture(nil, "ARTWORK"); b.pin:SetTexture(MEDIA .. "pin"); b.pin:SetSize(15, 15); b.pin:SetPoint("LEFT", 6, 0); b.pin:Hide()
    b.fs = Font(b, 13, P.tx); b.fs:SetJustifyH("LEFT"); b.fs:SetWordWrap(false)
    -- 던전 지역이면 이름 옆 성문 아이콘
    b.dun = b:CreateTexture(nil, "ARTWORK"); b.dun:SetTexture(FLM_ICONS .. "ic_dungeon"); b.dun:SetSize(15, 15)
    b.dun:SetPoint("LEFT", 4, 0); b.dun:Hide()
    b.tag = MakeChip(b); b.tag:SetHeight(14)
    b.n2 = MakeChip(b); b.n2:SetHeight(16); b.n2:SetPoint("RIGHT", -6, 0)
    b.n1 = MakeChip(b); b.n1:SetHeight(16)
    b.head = Font(b, 11, P.tx2); b.head:SetPoint("BOTTOMLEFT", 9, 3)
    b:SetScript("OnClick", function(self)
        if not self.key then return end
        zoneSel = self.key; board.offset = 0
        RefreshBoard()
    end)
    board.zbtn[i] = b
    return b
end

-- 이 지역 이름이 던전 · 공격대인가: 바깥 지역이 아니고 (던전 지도가 있거나 · 그 지역 퀘가 던전 퀘)
function DZ.IsZone(name, tagged)
    if not name or name == "all" or name == "turnin" then return false end
    if DZ.dz[name] ~= nil and not tagged then return DZ.dz[name] end
    local r = false
    if not ZoneIdByName(name) then
        -- 던전 지도(던전 종류)가 있거나, 그 지역 퀘가 전부 던전 · 공격대 퀘일 때만
        local dm = false
        local ok, kids = pcall(C_Map.GetMapChildrenInfo, 947, Enum.UIMapType.Dungeon, true)
        for _, k in ipairs(ok and kids or {}) do if k.name == name then dm = true break end end
        r = dm or (tagged and true or false)
    end
    DZ.dz[name] = r
    return r
end

local function PaintZones()
    local z, order = ZoneStats()
    -- 그 지역 퀘가 전부 던전 · 공격대 퀘면 던전 지역
    local dunTag, cnt = {}, {}
    for _, e in ipairs(log) do
        if not e.failed then
            local k = ZoneKey(e)
            cnt[k] = (cnt[k] or 0) + 1
            if e.tag == "dungeon" or e.tag == "raid" then dunTag[k] = (dunTag[k] or 0) + 1 end
        end
    end
    for k, n in pairs(dunTag) do dunTag[k] = (n == cnt[k]) or nil end
    local here = HereName()
    local cur = CurZone()
    local list = {}
    local tTodo, tDone = 0, 0
    for _, v in ipairs(order) do tTodo = tTodo + v.todo; tDone = tDone + v.done end
    list[#list + 1] = { key = "all", name = "모든 지역", todo = tTodo, done = tDone, dot = { 0.79, 0.7, 0.67 } }
    list[#list + 1] = { key = "turnin", name = "완료한 퀘만", todo = 0, done = tDone, dot = { 0.945, 0.851, 0.541 }, yellow = true }
    -- 파티와 같은 퀘 (파티일 때만) · 파티원이 둘 이상이면 파티원별 칸도
    if ns.PQ and IsInGroup and IsInGroup() and not (IsInRaid and IsInRaid()) then
        local PQ = ns.PQ
        PQ.Build()
        local st, sd = 0, 0
        for _, e in ipairs(log) do
            if e.id and not e.failed and PQ.cache[e.id] then if e.done then sd = sd + 1 else st = st + 1 end end
        end
        list[#list + 1] = { key = "party", name = "파티와 같은 퀘", todo = st, done = sd, dot = { 1, 0.56, 0.64 } }
        if #PQ.members > 1 then
            for _, m in ipairs(PQ.members) do
                if m.todo + m.done > 0 then
                    list[#list + 1] = { key = "party:" .. m.name, name = m.name, todo = m.todo, done = m.done, dot = PQ.ClassCol(m.cls) }
                end
            end
        end
    end
    -- 지금 있는 곳: 맨 위 따로 칸 (퀘가 없어도 보여요), 아래 목록에는 다시 안 나와요
    local hv = z[here] or { name = here, todo = 0, done = 0 }
    list[#list + 1] = { head = "지금 있는 곳" }
    list[#list + 1] = { key = here, name = here, todo = hv.todo, done = hv.done, here = true }
    local withTodo, onlyDone = {}, {}
    for _, v in ipairs(order) do
        if v.name ~= here then
            if v.todo > 0 then withTodo[#withTodo + 1] = v elseif v.done > 0 then onlyDone[#onlyDone + 1] = v end
        end
    end
    local function byHere(a, b)
        if (a.name == here) ~= (b.name == here) then return a.name == here end
        return (a.todo + a.done) > (b.todo + b.done)
    end
    table.sort(withTodo, byHere); table.sort(onlyDone, byHere)
    if #withTodo > 0 then
        list[#list + 1] = { head = "할 일이 있는 지역" }
        for _, v in ipairs(withTodo) do list[#list + 1] = { key = v.name, name = v.name, todo = v.todo, done = v.done } end
    end
    if #onlyDone > 0 then
        list[#list + 1] = { head = "완료만 있는 지역" }
        for _, v in ipairs(onlyDone) do list[#list + 1] = { key = v.name, name = v.name, todo = 0, done = v.done } end
    end
    local y, H = 0, board.zones:GetHeight()
    local W = board.zones:GetWidth()
    local n = 0
    for _, it in ipairs(list) do
        local h = it.head and 22 or 26
        if it.here then y = y + 3 end
        if y + h > H then break end
        n = n + 1
        local b = ZoneBtn(n)
        b.key = it.key
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", board.zones, "TOPLEFT", 0, -y); b:SetSize(W, h)
        if it.head then
            for _, t in ipairs(b.bg.tex) do t:Hide() end
            b.dot:Hide(); b.fs:Hide(); b.tag:Hide(); b.n1:Hide(); b.n2:Hide(); b.dun:Hide()
            b.head:SetText(it.head); b.head:Show()
            b:EnableMouse(false)
        else
            b:EnableMouse(true)
            b.head:Hide(); b.fs:Show()
            local on = (it.key == cur)
            for _, t in ipairs(b.bg.tex) do t:SetShown(on) end
            local c = on and P.ink or (it.yellow and { 0.945, 0.851, 0.541 } or P.tx)
            b.fs:SetTextColor(c[1], c[2], c[3]); b.fs:SetShadowColor(0, 0, 0, on and 0 or 0.85)
            b.fs:SetText(it.name)
            b.pin:Hide()
            if it.here then
                b.dot:Hide(); b.pin:Show()
                local pc = on and P.ink or P.acc
                b.pin:SetVertexColor(pc[1], pc[2], pc[3], 1)
                b.fs:ClearAllPoints(); b.fs:SetPoint("LEFT", b.pin, "RIGHT", 5, 0)
            elseif it.dot then
                b.dot:SetVertexColor(it.dot[1], it.dot[2], it.dot[3], 1); b.dot:Show()
                b.fs:ClearAllPoints(); b.fs:SetPoint("LEFT", b.dot, "RIGHT", 6, 0)
            else
                b.dot:Hide(); b.fs:ClearAllPoints(); b.fs:SetPoint("LEFT", 9, 0)
            end
            if it.here and it.todo + it.done == 0 then
                b.fs:SetText(it.name .. "  |cff8a7a76할 퀘 없음|r")
            end
            -- 숫자: ! = 할 일, ? = 반납 (둘 다 노랑 알약, 그림으로 구분)
            b.n1:SetIcon(FLM_ICONS .. "ic_todo"); b.n2:SetIcon(FLM_ICONS .. "ic_turnin")
            local right = b
            if it.done > 0 then b.n2:Set(tostring(it.done), "mid"); right = b.n2 else b.n2:Hide() end
            if it.todo > 0 then
                b.n1:ClearAllPoints()
                if right == b then b.n1:SetPoint("RIGHT", -6, 0) else b.n1:SetPoint("RIGHT", right, "LEFT", -3, 0) end
                b.n1:Set(tostring(it.todo), "mid")
            else b.n1:Hide() end
            b.tag:Hide()
            -- 던전이면 이름 앞에 성문 (지금 있는 곳은 핀 다음에)
            local isDun = DZ.IsZone(it.key, dunTag[it.key])
            b.dun:SetShown(isDun)
            b.dun:ClearAllPoints()
            if isDun then
                if it.here then
                    b.dun:SetPoint("LEFT", b.pin, "RIGHT", 3, 0)
                    b.fs:ClearAllPoints(); b.fs:SetPoint("LEFT", b.dun, "RIGHT", 3, 0)
                elseif not it.dot then
                    b.dun:SetPoint("LEFT", 5, 0)
                    b.fs:ClearAllPoints(); b.fs:SetPoint("LEFT", b.dun, "RIGHT", 3, 0)
                end
            end
            local used = (b.n1:IsShown() and b.n1:GetWidth() + 4 or 0) + (b.n2:IsShown() and b.n2:GetWidth() + 4 or 0) + (b.tag:IsShown() and b.tag:GetWidth() + 6 or 0)
            local left = (isDun and 23 or 9) + (it.here and 20 or 0)
            local avail = W - left - 8 - used
            -- 길면 글씨를 조금 작게 해서라도 다 보이게
            b.fs:SetFont(b.fs:GetFont(), 13, "")
            if b.fs:GetStringWidth() > avail then b.fs:SetFont(b.fs:GetFont(), 11.5, "") end
            b.fs:SetWidth(math.min(b.fs:GetStringWidth() + 2, avail))
        end
        b:Show()
        y = y + h + 2 + (it.here and 6 or 0)
    end
    for i = n + 1, #board.zbtn do board.zbtn[i]:Hide() end
    -- 지금 있는 곳 칸: 점선 상자
    local box = board.hereBox
    if not box then
        box = CreateFrame("Frame", nil, board.zones)
        box.d = {}
        local W2, H2 = board.zones:GetWidth() + 6, 32
        local function dash(x, y, w, h)
            local t = box:CreateTexture(nil, "OVERLAY"); t:SetTexture(WHITE)
            t:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 0.6); t:SetSize(w, h); t:SetPoint("TOPLEFT", x, -y)
        end
        for x = 6, W2 - 10, 9 do dash(x, 0, 5, 1.2); dash(x, H2 - 1.2, 5, 1.2) end
        for y = 6, H2 - 10, 9 do dash(0, y, 1.2, 5); dash(W2 - 1.2, y, 1.2, 5) end
        box:SetSize(W2, H2)
        board.hereBox = box
    end
    box:Hide()
    for i = 1, n do
        local b = board.zbtn[i]
        if b.key == here and b:IsShown() and b.fs:IsShown() and b.pin:IsShown() then
            box:ClearAllPoints(); box:SetPoint("CENTER", b, "CENTER", 0, 0); box:Show()
            break
        end
    end
end

RefreshBoard = function()
    if not (board and board:IsShown()) then return end
    PaintHead()
    PaintZones()
    PaintList()
    local order = PaintMap()
    PaintSummary(order)
    if board.PaintClean then board.PaintClean() end
end

local function Toggle(btn, label, get, set)
    local b = CreateFrame("Button", nil, board)
    b:SetHeight(24)
    b.bg = RR(b, 9, CHIP, "BACKGROUND", 0, 0)
    b.fs = Font(b, 12, P.tx); b.fs:SetPoint("CENTER", 0, 0); b.fs:SetText(label)
    b:SetWidth(b.fs:GetStringWidth() + 22)
    function b:Paint()
        local on = get()
        self.bg:SetColor(on and P.acc or CHIP)
        self.fs:SetTextColor(on and P.ink[1] or P.tx[1], on and P.ink[2] or P.tx[2], on and P.ink[3] or P.tx[3])
        self.fs:SetShadowColor(0, 0, 0, on and 0 or 0.85)
    end
    b:SetScript("OnClick", function() set(); board.offset = 0; RefreshBoard() end)
    b:SetScript("OnEnter", function(self) if not get() then self.bg:SetColor({ 0.26, 0.19, 0.18 }) end end)
    b:SetScript("OnLeave", function(self) self:Paint() end)
    board.filters[#board.filters + 1] = b
    return b
end

local function Start()
    CDB.route = BuildOrder()
    CDB.total = #CDB.route
    if #CDB.route == 0 then Print("먼저 하고 싶은 퀘를 골라요.") return end
    -- 따라가기 창이 보이게 르엘 UI 퀘스트 목록을 "르엘 퀘스트 판"으로
    if L and L.QuestTrackerMode and L.QuestTrackerMode() ~= "guide" and L.SetQuestTrackerMode then
        L:SetQuestTrackerMode("guide")
        Print("화면 퀘스트 목록을 Leel Quest로 바꿨어요. (허브 > 퀘스트 > 퀘스트 목록에서 바꿀 수 있어요)")
    end
    local trk = _G.ForgLevelingFrame
    if trk then trk:Show() end
    RefreshTracker(); RefreshBoard()
end

-- 토끼 추천: 이 지도에서 낮은 레벨 퀘부터, 근처(150m)에서 같이 할 수 있는 어렵지 않은 퀘를 묶어서
local REC_NEAR = 150
local function FillGuide(quiet)
    local m = PlayerMap()
    local px, py = PlayerXY(m)
    local lv = UnitLevel("player") or 1
    local grey = lv - ((GetQuestGreenRange and GetQuestGreenRange()) or 7) - 1   -- 이 레벨 이하 = 회색
    local function dist(ax, ay, bx, by)
        local yd = Yards(m, ax, ay, bx, by)
        return yd or (math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) * 15)
    end
    local pool, greys, dones = {}, {}, {}
    -- 파티 같이: 파티원과 같은 퀘만 (얼굴을 고르면 그 사람과 같은 퀘만)
    local pmode = CDB and CDB.mode == "party" and IsInGroup and IsInGroup() and ns.PQ
    local who = CDB and CDB.pqWho
    local anyWho = who and next(who) ~= nil
    local function Shared(e)
        if not pmode then return true end
        local l = ns.PQ.Of(e)
        if not l or #l == 0 then return false end
        if not anyWho then return true end
        for _, mm in ipairs(l) do if who[mm.name] then return true end end
        return false
    end
    for _, e in ipairs(log) do
        if e.id and not e.failed and Shared(e) then
            local x, y = QuestPos(e, m)
            if OnMap(x, y) then
                local it = { e = e, x = x, y = y }
                if e.done then dones[#dones + 1] = it
                else
                    local _, k = Diff(e)
                    e._partyAdd = nil
                    local partyOK = k == "hard" and PartyHardOK(e)
                    if k ~= "hard" or partyOK then              -- 어려움(+3 이상) · 파티는 빼요 (파티면 정예 · 파티 퀘는 넣어요)
                        if partyOK then e._partyAdd = true end
                        if (e.level or 0) <= grey then greys[#greys + 1] = it else pool[#pool + 1] = it end
                    end
                end
            end
        end
    end
    local order, bundles = {}, 0
    local cx, cy = px or 50, py or 50
    local function take(list, i) local it = table.remove(list, i); order[#order + 1] = it.e.id; return it end
    while #pool > 0 do
        -- 시작 퀘: 레벨 × 300 + 거리 가 가장 작은 것 (레벨이 1 낮으면 300m 더 멀어도 먼저)
        local bi, bs
        for i, it in ipairs(pool) do
            local sc = (it.e.level or 0) * 300 + dist(cx, cy, it.x, it.y)
            if not bs or sc < bs then bi, bs = i, sc end
        end
        local anchor = take(pool, bi)
        bundles = bundles + 1
        local members = { anchor }
        -- 근처 묶기: 같은 몹(목표 이름이 같은 퀘) 먼저, 그다음 가까운 순
        local function near(list)
            local found = {}
            for i, it in ipairs(list) do
                if dist(anchor.x, anchor.y, it.x, it.y) <= REC_NEAR then found[#found + 1] = i end
            end
            return found
        end
        local function sameMob(it)
            for _, o in ipairs(it.e.objs) do
                for _, ao in ipairs(anchor.e.objs) do if o.text == ao.text then return true end end
            end
            return false
        end
        for _, list in ipairs({ pool, greys }) do
            local idx = near(list)
            table.sort(idx, function(a, b)
                local sa, sb = sameMob(list[a]), sameMob(list[b])
                if sa ~= sb then return sa end
                return dist(anchor.x, anchor.y, list[a].x, list[a].y) < dist(anchor.x, anchor.y, list[b].x, list[b].y)
            end)
            local picked = {}
            for _, i in ipairs(idx) do picked[#picked + 1] = list[i] end
            for _, it in ipairs(picked) do
                for j, it2 in ipairs(list) do if it2 == it then table.remove(list, j) break end end
                order[#order + 1] = it.e.id; members[#members + 1] = it
            end
        end
        -- 이 묶음 근처에서 반납할 완료 퀘도 같이
        for i = #dones, 1, -1 do
            local it = dones[i]
            for _, mb in ipairs(members) do
                if dist(mb.x, mb.y, it.x, it.y) <= REC_NEAR then
                    table.remove(dones, i); order[#order + 1] = it.e.id
                    break
                end
            end
        end
        cx, cy = anchor.x, anchor.y
    end
    -- 남은 완료 퀘(이 지도에서 반납)는 맨 끝에 가까운 순
    table.sort(dones, function(a, b) return dist(cx, cy, a.x, a.y) < dist(cx, cy, b.x, b.y) end)
    for _, it in ipairs(dones) do order[#order + 1] = it.e.id end

    if #order == 0 then
        if not quiet then Print("토끼 추천: 이 지도엔 지금 추천할 퀘가 없어요. (어려움 · 파티 퀘는 빼요)") end
        if quiet then CDB.sel = {}; CDB.route = nil; CDB.rec = nil; RefreshBoard(); RefreshTracker() end
        return
    end
    CDB.sel = {}
    local doneNow = {}
    for _, id in ipairs(order) do
        CDB.sel[id] = true
        if byId[id] and byId[id].done then doneNow[id] = true end
    end
    CDB.rec = { order = order, done = doneNow, map = m }
    CDB.route = BuildOrder()
    CDB.total = #CDB.route
    if not quiet then Print(ns.T("토끼 추천: 낮은 레벨부터 묶음 %d개 · 퀘 %d개를 골랐어요."):format(bundles, #order)) end
    RefreshBoard(); RefreshTracker()
    if board and board.Toast then board.Toast() end
end

-- 토끼 자동이면 길을 알아서 다시 짜요 (퀘 받기 · 반납 · 포기 · 지역 이동 · 레벨 업 · 퀘판 열기)
local autoPending = false
local function AutoRoute()
    if not CDB or autoPending then return end
    if CDB.mode == "manual" then
        -- 직접 고르기: 고른 건 그대로, 순서만 지금 상태로 다시
        autoPending = true
        C_Timer.After(0.6, function()
            autoPending = false
            if CDB.mode == "manual" and CDB.route then
                CDB.route = BuildOrder(); CDB.total = #CDB.route
                RefreshBoard(); RefreshTracker()
                if board and board.Toast then board.Toast() end
            end
        end)
        return
    end
    if not AutoMode() then return end
    autoPending = true
    C_Timer.After(0.6, function()
        autoPending = false
        if AutoMode() then FillGuide(true) end
    end)
end

local StartTour     -- 사용법 안내 (아래에서 만들어요)
local function MakeBoard()
    if board then return board end
    board = CreateFrame("Frame", "LeelQuestBoard", UIParent)
    board:SetSize(1040, 600)
    board:SetFrameStrata("HIGH")
    board:SetToplevel(true)
    board:SetClampedToScreen(true)
    board:EnableMouse(true); board:SetMovable(true)
    board:RegisterForDrag("LeftButton")
    board:SetScript("OnDragStart", board.StartMoving)
    board:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local pt, _, rp, x, y = self:GetPoint()
        DB.boardPos = { pt, rp, x, y }
    end)
    local bp = DB.boardPos
    if bp then board:SetPoint(bp[1], UIParent, bp[2], bp[3], bp[4]) else board:SetPoint("CENTER", 0, 30) end
    Plate(board, 20, { 0.114, 0.082, 0.078, 0.97 }, { P.acc[1], P.acc[2], P.acc[3], 0.6 })
    tinsert(UISpecialFrames, "LeelQuestBoard")
    board.rows, board.filters, board.zbtn = {}, {}, {}

    -- 머리
    local bun = CreateFrame("Frame", nil, board); bun:SetSize(30, 30); bun:SetPoint("TOPLEFT", 18, -14)
    local bd = bun:CreateTexture(nil, "ARTWORK"); bd:SetTexture(MEDIA .. "circle"); bd:SetAllPoints(); bd:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
    local bi = bun:CreateTexture(nil, "OVERLAY"); bi:SetTexture(MEDIA .. "bunny"); bi:SetAllPoints()
    board.title = Font(board, 19, P.tx); board.title:SetPoint("LEFT", bun, "RIGHT", 10, 0)
    board.cLv = MakeChip(board); board.cLv:SetPoint("LEFT", board.title, "RIGHT", 10, 0)
    local close = CreateFrame("Button", nil, board); close:SetSize(26, 26); close:SetPoint("TOPRIGHT", -16, -16)
    RR(close, 8, CHIP, "BACKGROUND", 0, 0)
    local cx = close:CreateTexture(nil, "ARTWORK"); cx:SetTexture(MEDIA .. "hb_x"); cx:SetSize(14, 14); cx:SetPoint("CENTER")
    cx:SetVertexColor(P.tx2[1], P.tx2[2], P.tx2[3], 1)
    close:SetScript("OnClick", function() board:Hide() end)
    board.cLog = MakeChip(board); board.cLog:SetPoint("RIGHT", close, "LEFT", -10, 0)

    -- 왼쪽 지역 줄 (퀘스트 일지의 지역 머리처럼)
    board.zones = CreateFrame("Frame", nil, board)
    board.zones:SetPoint("TOPLEFT", 18, -56)
    board.zones:SetSize(196, 526)
    local zl = board:CreateTexture(nil, "ARTWORK"); zl:SetTexture(WHITE)
    zl:SetPoint("TOPLEFT", board.zones, "TOPRIGHT", 8, 0); zl:SetPoint("BOTTOMLEFT", board.zones, "BOTTOMRIGHT", 8, 0); zl:SetWidth(1)
    zl:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 0.15)

    -- 가운데 목록
    board.list = CreateFrame("Frame", nil, board)
    board.list:SetPoint("TOPLEFT", 232, -92)
    board.list:SetSize(372, 490)
    board.list:EnableMouseWheel(true)
    board.list:SetScript("OnMouseWheel", function(_, d)
        board.offset = math.max(0, (board.offset or 0) - d * 2)
        PaintList()
    end)
    board.more = Font(board, 11, DIM); board.more:SetPoint("BOTTOM", board.list, "BOTTOM", 0, -4); board.more:SetText("휠을 굴리면 더 있어요")
    board.empty = Font(board.list, 13, DIM); board.empty:SetPoint("TOP", 0, -60)
    board.empty:SetText("여기엔 퀘가 없어요.\n왼쪽에서 다른 지역을 골라 보세요.")

    -- 오른쪽 지도
    board.map = MakeMapPanel(board, 402, 268)
    board.map:SetPoint("TOPRIGHT", -18, -92)

    -- 요약
    local sum = CreateFrame("Frame", nil, board)
    sum:SetPoint("TOPLEFT", board.map, "BOTTOMLEFT", 0, -10); sum:SetPoint("TOPRIGHT", board.map, "BOTTOMRIGHT", 0, -10)
    sum:SetHeight(210)
    RR(sum, 13, { 0.141, 0.106, 0.102 }, "BACKGROUND", 0, 0)
    local function stat(x, label)
        local l = Font(sum, 11, DIM); l:SetPoint("TOPLEFT", x, -12); l:SetText(label)
        local v = Font(sum, 20, P.tx); v:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -4)
        return v
    end
    board.sCount = stat(14, "고른 퀘"); board.sTime = stat(90, "조심할 퀘"); board.sXP = stat(196, "경험치"); board.sLv = stat(300, "레벨")
    -- 조심할 퀘: 아래 작은 글 + 마우스를 올리면 목록
    board.sWarnSub = Font(sum, 10.5, DIM); board.sWarnSub:SetPoint("TOPLEFT", board.sTime, "BOTTOMLEFT", 0, -2)
    board.sWarnSub:SetWidth(104); board.sWarnSub:SetJustifyH("LEFT"); board.sWarnSub:SetWordWrap(false)
    local hov = CreateFrame("Frame", nil, sum); hov:SetPoint("TOPLEFT", 86, -8); hov:SetSize(108, 56)
    hov:EnableMouse(true)
    hov:SetScript("OnEnter", function(self)
        local list = board.warnList
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if not list or #list == 0 then
            ns.T.Set(GameTooltip, "조심할 퀘 없음", 0.62, 0.88, 0.56)
            ns.T.Add(GameTooltip, "정예 · 던전 퀘나 내 레벨보다 3 이상 높은 퀘가 없어요.", 0.8, 0.8, 0.8, true)
        else
            ns.T.Set(GameTooltip, ns.T("조심할 퀘 %d개"):format(#list), 1, 0.56, 0.56)
            for _, w in ipairs(list) do
                ns.T.Dbl(GameTooltip, w.e.title, "|cffff8f8f" .. w.why .. "|r  Lv " .. (w.e.level or "?"), 1, 1, 1, 1, 1, 1)
            end
            if board.warnParty then ns.T.Add(GameTooltip, (IsInGroup and IsInGroup()) and "파티 중이라 정예 · 파티 퀘도 길에 넣었어요 (던전 퀘는 던전 안에서만)." or "정예 · 던전 퀘는 길 맨 뒤로 보냈어요. 파티를 구해서 가요.", 0.8, 0.8, 0.8, true)
            else ns.T.Add(GameTooltip, "혼자 하면 위험할 수 있어요. 레벨을 조금 올리고 가요.", 0.8, 0.8, 0.8, true) end
        end
        GameTooltip:Show()
    end)
    hov:SetScript("OnLeave", function() GameTooltip:Hide() end)
    board.order = Font(sum, 12, P.tx); board.order:SetPoint("TOPLEFT", 14, -66); board.order:SetPoint("RIGHT", -14, 0)
    board.order:SetJustifyH("LEFT"); board.order:SetSpacing(4)
    board.sum = sum
    local legend = Font(sum, 10.5, DIM); legend:SetPoint("BOTTOMLEFT", 14, 14); legend:SetJustifyH("LEFT")
    legend:SetText(SRC_ICON.questie .. "Questie  " .. SRC_ICON.learned .. "잡던 곳  " .. SRC_ICON.game .. "게임 표시  " .. SRC_ICON.guide .. "길잡이 자료")

    -- "?" 사용법 (C안): 토끼가 말풍선으로 하나씩 알려줘요. 처음 열면 한 번 저절로
    local help = CreateFrame("Button", nil, board); help:SetSize(26, 26); help:SetPoint("RIGHT", board.cLog, "LEFT", -12, 0)
    -- E안: 토끼 동그라미 + 노란 "?" 뱃지
    local ho = help:CreateTexture(nil, "BACKGROUND"); ho:SetTexture(MEDIA .. "circle"); ho:SetPoint("TOPLEFT", -1.5, 1.5); ho:SetPoint("BOTTOMRIGHT", 1.5, -1.5); ho:SetVertexColor(0, 0, 0, 0.9)
    local hb = help:CreateTexture(nil, "BORDER"); hb:SetTexture(MEDIA .. "circle"); hb:SetAllPoints(); hb:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
    local hi = help:CreateTexture(nil, "ARTWORK"); hi:SetTexture(MEDIA .. "bunny"); hi:SetAllPoints()
    local badge = CreateFrame("Frame", nil, help); badge:SetSize(14, 14); badge:SetPoint("CENTER", help, "TOPRIGHT", -1, -1)
    badge:SetFrameLevel(help:GetFrameLevel() + 2)
    local bo2 = badge:CreateTexture(nil, "BACKGROUND"); bo2:SetTexture(MEDIA .. "circle"); bo2:SetPoint("TOPLEFT", -1.5, 1.5); bo2:SetPoint("BOTTOMRIGHT", 1.5, -1.5); bo2:SetVertexColor(0, 0, 0, 0.9)
    local by = badge:CreateTexture(nil, "BORDER"); by:SetTexture(MEDIA .. "circle"); by:SetAllPoints(); by:SetVertexColor(1, 0.824, 0.478, 1)
    help.fs = Font(badge, 11, P.ink); help.fs:SetPoint("CENTER", 0, 0); help.fs:SetText("?"); help.fs:SetShadowColor(0, 0, 0, 0)
    local hh = help:CreateTexture(nil, "HIGHLIGHT"); hh:SetTexture(MEDIA .. "circle"); hh:SetAllPoints(); hh:SetVertexColor(1, 1, 1, 0.25); hh:SetBlendMode("ADD")
    help:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); ns.T.Set(GameTooltip, "사용법"); ns.T.Add(GameTooltip, "토끼가 하나씩 알려줘요", 0.85, 0.85, 0.85); GameTooltip:Show()
    end)
    help:SetScript("OnLeave", function() GameTooltip:Hide() end)
    board.StartTour = function() if StartTour then StartTour() end end
    help:SetScript("OnClick", function() board.StartTour() end)
    board.help = help

    ------------------------------------------------------------------
    -- 머리 줄 세 칸 스위치: [토끼 자동] [직접 고르기] [모두 빼기]  (길은 저절로 다시 짜요)
    ------------------------------------------------------------------
    do
        local seg = CreateFrame("Frame", nil, board)
        seg:SetHeight(30)
        seg:SetPoint("RIGHT", help, "LEFT", -14, 0)
        Plate(seg, 15, { 0.098, 0.075, 0.078, 1 }, { 0.29, 0.204, 0.22, 1 })
        local OFF_ON, OFF_TX = { 0.29, 0.15, 0.16 }, { 1, 0.69, 0.69 }
        local defs = {
            { key = "auto", label = "토끼 자동", icon = "bunny",
              tip = { "토끼 자동", "토끼가 이 지역 퀘로 길을 짜고, 퀘를 받거나 끝내면 알아서 다시 짜요", "낮은 레벨부터 · 근처(150m)끼리 · 근처 반납 같이 · 어려움(+3) · 파티 퀘는 빼요" } },
            { key = "party", label = "파티 같이",
              tip = { "파티 같이", "파티원과 같은 퀘만 골라서 토끼가 길을 짜요 (상대가 르엘 UI가 없어도 돼요)", "지도 위 얼굴을 누르면 그 사람과 같은 퀘만 · 파티가 아니면 토끼 자동과 같아요" } },
            { key = "manual", label = "직접 고르기",
              tip = { "직접 고르기", "네모로 하고 싶은 퀘만 골라요. 고를 때마다 길 순서는 저절로 다시 짜요", "처음엔 토끼가 고른 것에서 시작해요" } },
            { key = "off", label = "모두 빼기",
              tip = { "모두 빼기", "길 · 지도 번호 · 추적창 길 안내를 모두 꺼요", "다른 칸을 누르면 다시 켜져요" } },
        }
        local function Mode() return (CDB and CDB.mode == "manual" and "manual") or (CDB and CDB.mode == "off" and "off") or (CDB and CDB.mode == "party" and "party") or "auto" end
        local function Guide()   -- 화면 퀘스트 목록을 Leel Quest로 (길이 있을 때만)
            if CDB.route and #CDB.route > 0 and L and L.QuestTrackerMode and L.QuestTrackerMode() ~= "guide" and L.SetQuestTrackerMode then
                L:SetQuestTrackerMode("guide")
            end
            local trk = _G.ForgLevelingFrame
            if trk and CDB.route and #CDB.route > 0 then trk:Show() end
        end
        local function Pick(key)
            if key == "auto" then
                CDB.mode = nil; FillGuide(true)
            elseif key == "party" then
                CDB.mode = "party"; FillGuide(true)
            elseif key == "manual" then
                CDB.mode = "manual"
                if not next(Sel()) then FillGuide(true) end     -- 빈 상태면 토끼가 고른 것에서 시작
                board.Rebuild(true)
            else
                CDB.mode = "off"; CDB.sel = {}; CDB.route = nil; CDB.rec = nil
                RefreshBoard(); RefreshTracker()
            end
            if key ~= "off" then Guide(); board.Toast(true) end
            board.offset = 0
            board.PaintSeg()
        end
        local btns = {}
        for _, d in ipairs(defs) do
            local b = CreateFrame("Button", nil, seg)
            b:SetHeight(24)
            b:SetFrameLevel(seg:GetFrameLevel() + 2)
            b.bg = RR(b, 12, P.acc, "BACKGROUND", 3, 0)
            b.fs = (L and L.LWrap) and L.LWrap(b:CreateFontString(nil, "OVERLAY")) or b:CreateFontString(nil, "OVERLAY")
            local ff = board.title:GetFont()
            b.fs:SetFont(ff or STANDARD_TEXT_FONT, 12, "")
            b.fs:SetShadowOffset(1, -1)
            if d.icon then
                b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetTexture(MEDIA .. d.icon); b.ic:SetSize(16, 16)
            end
            b.label = d.label
            b.key = d.key
            b:SetScript("OnClick", function() Pick(d.key) end)
            b:SetScript("OnEnter", function(self)
                if Mode() ~= d.key then self.bg:SetColor({ 0.24, 0.18, 0.17 }); for _, t in ipairs(self.bg.tex or {}) do t:Show() end end
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); ns.T.Set(GameTooltip, d.tip[1])
                ns.T.Add(GameTooltip, d.tip[2], 1, 1, 1, true); ns.T.Add(GameTooltip, d.tip[3], 0.8, 0.8, 0.8, true)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide(); board.PaintSeg() end)
            btns[#btns + 1] = b
        end
        -- 글자 폭은 그릴 때마다 다시 재서 놓아요 (처음엔 글꼴이 늦게 읽혀 폭이 0일 수 있음)
        local function Layout()
            local x = 3
            for _, b in ipairs(btns) do
                b.fs:SetText(b.label)
                local tw = b.fs:GetStringWidth() or 0
                if tw < 10 then tw = #b.label * 3 end
                local iw = b.ic and 21 or 0
                local w = math.floor(tw + iw + 24 + 0.5)
                b:SetWidth(w)
                b:ClearAllPoints(); b:SetPoint("LEFT", seg, "LEFT", x, 0)
                b.fs:ClearAllPoints(); b.fs:SetPoint("CENTER", b, "CENTER", iw / 2, 0)
                if b.ic then b.ic:ClearAllPoints(); b.ic:SetPoint("RIGHT", b.fs, "LEFT", -5, 0) end
                x = x + w + 2
            end
            seg:SetWidth(x + 1)
        end
        board.PaintSeg = function()
            Layout()
            local cur = Mode()
            for _, b in ipairs(btns) do
                local on = b.key == cur
                for _, t in ipairs(b.bg.tex or {}) do t:SetShown(on) end
                if on then b.bg:SetColor(b.key == "off" and OFF_ON or P.acc) end
                local c = on and (b.key == "off" and OFF_TX or P.ink) or P.tx
                b.fs:SetTextColor(c[1], c[2], c[3], 1); b.fs:SetShadowColor(0, 0, 0, on and 0 or 0.85)
                if b.ic then b.ic:SetAlpha(on and 1 or 0.6) end
            end
        end
        -- 파티원 얼굴 줄: 누르면 그 사람과 같은 퀘만 (여러 명 = 합쳐서 · 다시 누르면 풀기)
        local pqRow = CreateFrame("Frame", nil, board)
        pqRow:SetHeight(24); pqRow:SetPoint("BOTTOMLEFT", board.map, "TOPLEFT", 0, 6); pqRow:SetPoint("BOTTOMRIGHT", board.map, "TOPRIGHT", 0, 6)
        pqRow.pills = {}
        pqRow.hint = Font(pqRow, 11, DIM)
        local function PillFor(i)
            local b = pqRow.pills[i]
            if b then return b end
            b = CreateFrame("Button", nil, pqRow); b:SetHeight(22)
            b.bg = RR(b, 11, CHIP, "BACKGROUND", 0, 0)
            b.dot = b:CreateTexture(nil, "ARTWORK"); b.dot:SetTexture(MEDIA .. "circle"); b.dot:SetSize(14, 14); b.dot:SetPoint("LEFT", 5, 0)
            b.fs = Font(b, 11.5, P.tx); b.fs:SetPoint("LEFT", b.dot, "RIGHT", 5, 0)
            b:SetScript("OnClick", function(self)
                CDB.pqWho = CDB.pqWho or {}
                CDB.pqWho[self.name] = (not CDB.pqWho[self.name]) or nil
                FillGuide(true); Guide(); board.Toast(true); board.PaintSeg()
            end)
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP"); ns.T.Set(GameTooltip, self.name)
                ns.T.Add(GameTooltip, ns.T("같은 퀘 %d개 · 누르면 이 사람과 같은 퀘만"):format(self.n or 0), 1, 1, 1, true)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            pqRow.pills[i] = b
            return b
        end
        local function PaintPQ()
            local show = Mode() == "party" and IsInGroup and IsInGroup() and ns.PQ
            pqRow:SetShown(show and true or false)
            if not show then return end
            ns.PQ.Build(true)
            local who = CDB.pqWho or {}
            local x = 0
            for i, m in ipairs(ns.PQ.members) do
                local b = PillFor(i)
                b.name, b.n = m.name, (m.todo or 0) + (m.done or 0)
                b.fs:SetText(m.name .. "  |cff9d8a80" .. b.n .. "|r")
                local c = ns.PQ.ClassCol and ns.PQ.ClassCol(m.cls) or P.tx
                b.dot:SetVertexColor(c[1], c[2], c[3], 1)
                local on = who[m.name]
                b.bg:SetColor(on and P.acc or CHIP)
                b.fs:SetTextColor(on and P.ink[1] or P.tx[1], on and P.ink[2] or P.tx[2], on and P.ink[3] or P.tx[3], 1)
                local w = (b.fs:GetStringWidth() or 40) + 30
                b:SetWidth(w); b:ClearAllPoints(); b:SetPoint("LEFT", pqRow, "LEFT", x, 0); b:Show()
                x = x + w + 6
            end
            for i = #ns.PQ.members + 1, #pqRow.pills do pqRow.pills[i]:Hide() end
            pqRow.hint:ClearAllPoints(); pqRow.hint:SetPoint("LEFT", pqRow, "LEFT", x + 4, 0)
            pqRow.hint:SetText(next(who) and "고른 사람과 같은 퀘만" or "얼굴을 누르면 그 사람과 같은 퀘만")
        end
        local paintSeg = board.PaintSeg
        board.PaintSeg = function() paintSeg(); PaintPQ() end
        local pev = CreateFrame("Frame", nil, board)
        pev:RegisterEvent("GROUP_ROSTER_UPDATE")
        pev:SetScript("OnEvent", function()
            if CDB and CDB.pqWho and ns.PQ then   -- 나간 사람은 고른 목록에서 빼요
                ns.PQ.Build(true)
                local here = {}
                for _, m in ipairs(ns.PQ.members) do here[m.name] = true end
                for n in pairs(CDB.pqWho) do if not here[n] then CDB.pqWho[n] = nil end end
            end
            if board:IsShown() then PaintPQ() end
            if CDB and CDB.mode == "party" then FillGuide(true) end
        end)
        board.PaintSeg()
        board.seg = seg
        board.fFirst, board.fRec = seg, seg

        -- 길 다시 짜기 (단추 없이 저절로) + 지도 위 "↻ 길을 다시 짰어요"
        local toast = CreateFrame("Frame", nil, board)
        toast:SetFrameLevel(board:GetFrameLevel() + 30)
        toast:SetHeight(24); toast:SetPoint("TOPRIGHT", board.map, "TOPRIGHT", -10, -10)
        Plate(toast, 12, { 0.07, 0.05, 0.055, 0.94 }, { P.acc[1], P.acc[2], P.acc[3], 1 })
        toast.fs = Font(toast, 12, P.tx); toast.fs:SetPoint("CENTER", 0, 0); toast.fs:SetText("길을 다시 짰어요")
        toast:SetWidth(toast.fs:GetStringWidth() + 26)
        toast:Hide()
        local lastSig
        board.Toast = function(force)
            local sig = CDB and CDB.route and table.concat(CDB.route, ",") or ""
            if sig == lastSig and not force then return end
            lastSig = sig
            if not board:IsShown() or sig == "" then return end
            toast:Show(); toast.t = GetTime()
            C_Timer.After(1.6, function() if toast.t and GetTime() - toast.t >= 1.55 then toast:Hide() end end)
        end
        board.Rebuild = function(quiet)
            CDB.route = BuildOrder(); CDB.total = #CDB.route
            if #CDB.route == 0 then CDB.route = nil end
            RefreshTracker(); RefreshBoard()
            if not quiet then board.Toast() end
        end

        ------------------------------------------------------------------
        -- 검색 칸 (목록 맨 위, 늘 보임): 모든 지역에서 퀘 이름 · 목표 · NPC 찾기
        ------------------------------------------------------------------
        local sb = CreateFrame("EditBox", nil, board)
        board.sb = sb
        sb:SetSize(212, 30); sb:SetPoint("TOPLEFT", board, "TOPLEFT", 232, -54)
        -- 정렬 메뉴 (검색 칸 오른쪽): 누르면 고르기 목록 · 고른 정렬은 기억
        do
            sortBy = DB.listSort or "near"
            local function Label(k) for _, o in ipairs(SORTS) do if o[1] == k then return o[2] end end return "가까운 순" end
            local sbn = CreateFrame("Button", nil, board)
            sbn:SetSize(118, 30); sbn:SetPoint("LEFT", sb, "RIGHT", 6, 0)
            Plate(sbn, 15, { 0.098, 0.075, 0.078, 1 }, { 0.29, 0.204, 0.22, 1 })
            sbn.fs = Font(sbn, 12, P.tx); sbn.fs:SetPoint("LEFT", 12, 0); sbn.fs:SetWidth(84); sbn.fs:SetJustifyH("LEFT"); sbn.fs:SetWordWrap(false)
            sbn.ar = sbn:CreateTexture(nil, "ARTWORK"); sbn.ar:SetTexture(MEDIA .. "hb_down"); sbn.ar:SetSize(10, 10)
            sbn.ar:SetPoint("RIGHT", -10, 0); sbn.ar:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
            local function Paint() sbn.fs:SetText(Label(sortBy)) end
            Paint()
            local menu = CreateFrame("Frame", nil, board)
            menu:SetFrameStrata("FULLSCREEN_DIALOG"); menu:EnableMouse(true); menu:Hide()
            menu:SetPoint("TOPRIGHT", sbn, "BOTTOMRIGHT", 0, -4)
            Plate(menu, 12, { 0.125, 0.094, 0.086, 0.98 }, { P.acc[1], P.acc[2], P.acc[3], 0.6 })
            menu.items = {}
            local w = 150
            for i, o in ipairs(SORTS) do
                local b = CreateFrame("Button", nil, menu)
                b:SetHeight(24); b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 25); b:SetPoint("TOPRIGHT", -6, -6 - (i - 1) * 25)
                b.hl = RR(b, 10, { 1, 1, 1 }, "BACKGROUND", 2, 0)
                b.fs = Font(b, 12.5, P.tx); b.fs:SetPoint("LEFT", 10, 0); b.fs:SetText(o[2])
                w = math.max(w, b.fs:GetStringWidth() + 36)
                b:SetScript("OnClick", function()
                    sortBy = o[1]; DB.listSort = o[1]; menu:Hide(); Paint()
                    board.offset = 0; RefreshBoard()
                end)
                b:SetScript("OnEnter", function(self) if sortBy ~= o[1] then self.hl:SetColor({ 1, 1, 1 }, 0.08) end end)
                b:SetScript("OnLeave", function(self) if sortBy ~= o[1] then self.hl:SetColor({ 1, 1, 1 }, 0) end end)
                b.key = o[1]
                menu.items[i] = b
            end
            menu:SetSize(w, #SORTS * 25 + 12)
            local function PaintMenu()
                for _, b in ipairs(menu.items) do
                    local on = b.key == sortBy
                    b.hl:SetColor(on and P.acc or { 1, 1, 1 }, on and 1 or 0)
                    local c = on and (P.ink or { 0.23, 0.11, 0.14 }) or P.tx
                    b.fs:SetTextColor(c[1], c[2], c[3])
                end
            end
            menu:SetScript("OnUpdate", function(self)
                if not self:IsMouseOver(20, -20, -20, 20) and not sbn:IsMouseOver() then
                    self.away = (self.away or 0) + 1
                    if self.away > 40 then self:Hide() end
                else self.away = 0 end
            end)
            sbn:SetScript("OnClick", function() if menu:IsShown() then menu:Hide() else PaintMenu(); menu.away = 0; menu:Show() end end)
            sbn:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); ns.T.Set(GameTooltip, "목록 정렬", 1, 0.84, 0.88)
                ns.T.Add(GameTooltip, "같은 레벨이면 가까운 순 · 고른 정렬은 기억해요", 0.8, 0.8, 0.8); GameTooltip:Show()
            end)
            sbn:SetScript("OnLeave", function() GameTooltip:Hide() end)
            board:HookScript("OnHide", function() menu:Hide() end)
        end
        -- 정리 단추 (정렬 메뉴 오른쪽): 누르면 네모가 휴지통 네모 · 여러 개 골라서 한 번에 포기
        do
            local cb = CreateFrame("Button", nil, board)
            cb:SetSize(30, 30); cb:SetPoint("TOPLEFT", sb, "TOPLEFT", 212 + 6 + 118 + 6, 0)
            local _, cEdge = Plate(cb, 15, { 0.098, 0.075, 0.078, 1 }, { 0.29, 0.204, 0.22, 1 })
            local fill = RR(cb, 14, { 1, 0.56, 0.62 }, "BACKGROUND", 1, 1)
            local ic = cb:CreateTexture(nil, "ARTWORK"); ic:SetTexture(MEDIA .. "ic_trash"); ic:SetSize(14, 14); ic:SetPoint("CENTER")
            local bar = CreateFrame("Frame", nil, board)
            bar:SetFrameLevel(board:GetFrameLevel() + 20)
            bar:SetHeight(38); bar:SetPoint("BOTTOMLEFT", board.list, "BOTTOMLEFT", 0, -8); bar:SetPoint("BOTTOMRIGHT", board.list, "BOTTOMRIGHT", 0, -8)
            Plate(bar, 12, { 0.23, 0.10, 0.12, 0.97 }, { 1, 0.56, 0.62, 1 })
            local bi = bar:CreateTexture(nil, "ARTWORK"); bi:SetTexture(MEDIA .. "ic_trash"); bi:SetSize(14, 14); bi:SetPoint("LEFT", 12, 0)
            bi:SetVertexColor(1, 0.7, 0.75, 1)
            bar.fs = Font(bar, 12.5, P.tx); bar.fs:SetPoint("LEFT", bi, "RIGHT", 7, 0)
            local function SBtn(label, red)
                local b = CreateFrame("Button", nil, bar); b:SetHeight(24)
                b.bg = RR(b, 10, red and { 1, 0.56, 0.62 } or CHIP, "BACKGROUND", 0, 0)
                b.fs = Font(b, 12, red and { 0.1, 0.04, 0.05 } or P.tx); b.fs:SetPoint("CENTER")
                if red then b.fs:SetShadowColor(0, 0, 0, 0) end
                function b:Set(t) self.fs:SetText(t); self:SetWidth(self.fs:GetStringWidth() + 22) end
                b:Set(label)
                return b
            end
            bar.go = SBtn("포기", true); bar.go:SetPoint("RIGHT", -8, 0)
            bar.clear = SBtn("모두 풀기", false); bar.clear:SetPoint("RIGHT", bar.go, "LEFT", -6, 0)
            bar:Hide()
            local function Count() local n = 0; for _ in pairs(board.cleanSel or {}) do n = n + 1 end return n end
            board.PaintClean = function()
                local on = board.cleanMode and true or false
                for _, t in ipairs(fill.tex) do t:SetShown(on) end
                ic:SetVertexColor(on and 0.1 or P.tx2[1], on and 0.04 or P.tx2[2], on and 0.05 or P.tx2[3], 1)
                if cEdge and cEdge.SetColor then cEdge:SetColor(on and { 1, 0.56, 0.62, 1 } or { 0.29, 0.204, 0.22, 1 }) end
                bar:SetShown(on)
                if board.more then board.more:SetShown(not on) end
                if on then
                    local n = Count()
                    bar.fs:SetText(n > 0 and ("|cffffd6e0" .. n .. "개|r 골랐어요") or "포기할 퀘를 네모로 골라요")
                    bar.go:Set(n > 0 and (n .. "개 포기") or (ns.T.EN() and "Abandon" or "포기")); bar.go:SetAlpha(n > 0 and 1 or 0.45)
                end
            end
            cb:SetScript("OnClick", function()
                board.cleanMode = not board.cleanMode
                board.cleanSel = {}
                if board.cleanMode then   -- 버려도 되는 퀘는 미리 골라 둬요
                    for _, e in ipairs(log) do if e.id and ns.LQJunk(e) then board.cleanSel[e.id] = true end end
                end
                RefreshBoard()
            end)
            cb:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                ns.T.Set(GameTooltip, board.cleanMode and "정리 끝내기" or "퀘 정리하기", 1, 0.84, 0.88)
                ns.T.Add(GameTooltip, "여러 퀘를 골라서 한 번에 포기해요", 0.8, 0.8, 0.8)
                ns.T.Add(GameTooltip, "\"버려도 돼요\" 퀘는 미리 골라 둬요", 0.8, 0.8, 0.8)
                GameTooltip:Show()
            end)
            cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
            bar.clear:SetScript("OnClick", function() board.cleanSel = {}; RefreshBoard() end)
            bar.go:SetScript("OnClick", function()
                local list = {}
                for _, e in ipairs(log) do if e.id and board.cleanSel[e.id] then list[#list + 1] = { id = e.id, title = e.title, index = e.index } end end
                if #list == 0 then return end
                local names = {}
                for i, q in ipairs(list) do if i <= 6 then names[#names + 1] = "· " .. q.title end end
                if #list > 6 then names[#names + 1] = ns.T("· 외 %d개"):format(#list - 6) end
                StaticPopupDialogs["LEELQ_ABANDON_MANY"] = {
                    text = ns.T("|cfff2b3c2%d개|r 퀘스트를 포기할까요?\n\n%s\n\n진행한 목표와 받은 퀘스트 아이템이 사라져요."),
                    button1 = ns.T.EN() and "Abandon" or "포기", button2 = ns.T("취소"),
                    OnAccept = function(_, data)
                        local okN, i = 0, 0
                        local function Next()
                            i = i + 1
                            local q = data[i]
                            if not q then
                                Print(ns.T("퀘스트 %d개를 포기했어요."):format(okN))
                                board.cleanMode = false; board.cleanSel = {}
                                C_Timer.After(0.5, function() ReadLog(); RefreshBoard(); RefreshTracker() end)
                                return
                            end
                            if ns.LQAbandon(q) then okN = okN + 1 else Print(q.title .. " 퀘스트는 포기하지 못했어요.") end
                            C_Timer.After(0.25, Next)   -- 하나씩 천천히 (게임이 한 번에 하나만 받아요)
                        end
                        Next()
                    end,
                    timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
                }
                StaticPopup_Show("LEELQ_ABANDON_MANY", #list, table.concat(names, "\n"), list)
            end)
            board:HookScript("OnHide", function() board.cleanMode = false; board.cleanSel = {} end)
        end
        sb:SetAutoFocus(false); sb:SetMaxLetters(40)
        local ff = board.title:GetFont()
        sb:SetFont(ff or STANDARD_TEXT_FONT, 13, "")
        sb:SetTextColor(1, 1, 1)
        sb:SetTextInsets(32, 30, 0, 0)
        local _, sEdge = Plate(sb, 15, { 0.098, 0.075, 0.078, 1 }, { 0.29, 0.204, 0.22, 1 })
        local mag = sb:CreateTexture(nil, "ARTWORK"); mag:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
        mag:SetSize(14, 14); mag:SetPoint("LEFT", 12, -1); mag:SetVertexColor(P.tx2[1], P.tx2[2], P.tx2[3], 1)
        local ph = Font(sb, 12.5, DIM); ph:SetPoint("LEFT", 32, 0); ph:SetText("퀘 이름 · 목표 · NPC 찾기")
        local clr = CreateFrame("Button", nil, sb); clr:SetSize(20, 20); clr:SetPoint("RIGHT", -6, 0)
        RR(clr, 10, CHIP, "BACKGROUND", 0, 0)
        local cxx = clr:CreateTexture(nil, "ARTWORK"); cxx:SetTexture(MEDIA .. "hb_x"); cxx:SetSize(9, 9); cxx:SetPoint("CENTER")
        cxx:SetVertexColor(P.tx2[1], P.tx2[2], P.tx2[3], 1)
        clr:Hide()
        local function Edge(on) if sEdge and sEdge.SetColor then sEdge:SetColor(on and { P.acc[1], P.acc[2], P.acc[3], 1 } or { 0.29, 0.204, 0.22, 1 }) end end
        local function Upd()
            local raw = sb:GetText() or ""
            local t = raw:gsub("^%s+", ""):gsub("%s+$", "")
            board.queryRaw = t
            board.query = (t ~= "") and t:lower() or nil
            ph:SetShown(raw == "" and not sb:HasFocus())
            clr:SetShown(raw ~= "")
        end
        sb:SetScript("OnTextChanged", function() Upd(); board.offset = 0; board.expanded = nil; RefreshBoard() end)
        sb:SetScript("OnEditFocusGained", function() Edge(true); Upd() end)
        sb:SetScript("OnEditFocusLost", function() Edge(sb:GetText() ~= ""); Upd() end)
        sb:SetScript("OnEscapePressed", function(self) if self:GetText() ~= "" then self:SetText("") else self:ClearFocus() end end)
        sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        clr:SetScript("OnClick", function() sb:SetText(""); sb:ClearFocus() end)
        board.search = sb
    end
    board:HookScript("OnShow", function()
        if not DB.helpSeen then
            DB.helpSeen = true
            C_Timer.After(0.4, function() if board:IsShown() then board.StartTour() end end)
        end
    end)
    board:SetScript("OnShow", function()
        board.map.mapID = nil; zoneSel = nil; board.offset = 0
        if board.search and board.search:GetText() ~= "" then board.search:SetText("") end
        ReadLog(); RefreshBoard()
    end)
    local acc = 0
    board:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        if acc > 0.25 then acc = 0; PaintMap() end
    end)
    board:Hide()
    return board
end

----------------------------------------------------------------------
-- 사용법 안내 (C안): 판을 어둡게 하고 한 곳만 밝혀서, 토끼가 말풍선으로 하나씩
----------------------------------------------------------------------
local TOUR = {
    { "zones", "지역 고르기", "왼쪽에서 퀘를 할 지역을 눌러요.\n지금 있는 곳이 맨 위에 있어요. 숫자는 할 일 · 완료 수예요." },
    { "list", "하고 싶은 퀘 체크", "네모를 눌러 체크하면 길에 들어가요.\n빨간 Lv은 어려운 퀘, \"정예\" · \"던전\"은 혼자 하기 힘들어요. X는 퀘 포기." },
    { "filter", "토끼 자동 · 직접 고르기 · 모두 빼기", "\"토끼 자동\"이면 제가 낮은 레벨부터 가까운 것끼리 길을 짜요.\n\"직접 고르기\"는 네모로 골라요. 어느 쪽이든 길은 저절로 다시 짜여요.\n\"모두 빼기\"는 길 안내를 꺼요." },
    { "map", "지도에서 확인", "고른 퀘가 번호로 찍히고, 분홍 점선이 가는 순서예요.\n오른쪽 아래 \"조심할 퀘\"에 마우스를 올리면 위험한 퀘가 보여요." },
    { "go", "출발!", "길이 짜이면 Leel Quest 창이 당근으로 길을 알려줘요. 출발 단추는 없어요.\n위의 검색 칸으로 모든 지역 퀘를 찾을 수 있어요. 언제든 \"?\"로 다시 볼 수 있어요." },
}
local function MakeTour()
    if board.tour then return board.tour end
    local t = CreateFrame("Frame", nil, board)
    t:SetAllPoints(board); t:SetFrameLevel(board:GetFrameLevel() + 60); t:EnableMouse(true)
    t.dim = {}
    for i = 1, 4 do
        local d = t:CreateTexture(nil, "BACKGROUND"); d:SetTexture(WHITE); d:SetVertexColor(0.047, 0.031, 0.027, 0.78)
        t.dim[i] = d
    end
    t.edge = {}
    for i = 1, 4 do
        local e = t:CreateTexture(nil, "BORDER"); e:SetTexture(WHITE); e:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
        t.edge[i] = e
    end
    -- 토끼
    t.bun = CreateFrame("Frame", nil, t); t.bun:SetSize(74, 74)
    local bo = t.bun:CreateTexture(nil, "BACKGROUND"); bo:SetTexture(MEDIA .. "circle"); bo:SetPoint("TOPLEFT", -2.5, 2.5); bo:SetPoint("BOTTOMRIGHT", 2.5, -2.5); bo:SetVertexColor(0, 0, 0, 0.9)
    local bc = t.bun:CreateTexture(nil, "BORDER"); bc:SetTexture(MEDIA .. "circle"); bc:SetAllPoints(); bc:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
    local bi = t.bun:CreateTexture(nil, "ARTWORK"); bi:SetTexture(MEDIA .. "bunny"); bi:SetPoint("TOPLEFT", 6, -6); bi:SetPoint("BOTTOMRIGHT", -6, 6)
    local ag = t.bun:CreateAnimationGroup(); ag:SetLooping("BOUNCE")
    local tr = ag:CreateAnimation("Translation"); tr:SetOffset(0, 5); tr:SetDuration(0.7); tr:SetSmoothing("IN_OUT")
    t.bunAnim = ag
    -- 말풍선
    local b = CreateFrame("Frame", nil, t); b:SetSize(360, 120)
    Plate(b, 14, { 0.125, 0.094, 0.086, 0.98 }, { P.acc[1], P.acc[2], P.acc[3], 1 })
    b.title = Font(b, 16, P.accHi); b.title:SetPoint("TOPLEFT", 16, -14); b.title:SetPoint("RIGHT", -16, 0); b.title:SetJustifyH("LEFT")
    b.body = Font(b, 12.5, P.tx); b.body:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -7); b.body:SetPoint("RIGHT", -16, 0)
    b.body:SetJustifyH("LEFT"); b.body:SetSpacing(3); b.body:SetWordWrap(true)
    b.dots = {}
    for i = 1, #TOUR do
        local d = b:CreateTexture(nil, "ARTWORK"); d:SetTexture(MEDIA .. "circle"); d:SetSize(8, 8)
        d:SetPoint("BOTTOMLEFT", 16 + (i - 1) * 13, 16)
        b.dots[i] = d
    end
    b.next = Button(b, "다음", true, function() t.Go(t.step + 1) end, 56)
    b.next:SetPoint("BOTTOMRIGHT", -12, 10)
    b.prev = Button(b, "이전", false, function() t.Go(t.step - 1) end, 56)
    b.prev:SetPoint("RIGHT", b.next, "LEFT", -6, 0)
    b.skip = CreateFrame("Button", nil, b); b.skip:SetSize(60, 20); b.skip:SetPoint("RIGHT", b.prev, "LEFT", -6, 0)
    b.skip.fs = Font(b.skip, 11.5, DIM); b.skip.fs:SetPoint("RIGHT", 0, 0); b.skip.fs:SetText("건너뛰기")
    b.skip:SetScript("OnClick", function() t:Hide() end)
    t.bub = b
    t:SetScript("OnMouseUp", function(_, btn) if btn == "RightButton" then t:Hide() end end)
    t:SetScript("OnHide", function() t.bunAnim:Stop() end)

    local function Target(key)
        if key == "zones" then return board.zones
        elseif key == "list" then return board.list
        elseif key == "filter" then return board.fFirst, board.fRec
        elseif key == "map" then return board.map
        elseif key == "go" then return board.sum end
    end
    function t.Go(i)
        if i < 1 then i = 1 end
        if i > #TOUR then t:Hide(); return end
        t.step = i
        local st = TOUR[i]
        local a, a2 = Target(st[1])
        local L0, T0 = board:GetLeft(), board:GetTop()
        local W, H = board:GetWidth(), board:GetHeight()
        local l, r, top, bot = 20, 200, 60, 200
        if a and a:GetLeft() and L0 then
            l, r = a:GetLeft() - L0, a:GetRight() - L0
            top, bot = T0 - a:GetTop(), T0 - a:GetBottom()
            if a2 and a2:GetLeft() then
                r = math.max(r, a2:GetRight() - L0); bot = math.max(bot, T0 - a2:GetBottom())
            end
        end
        local pad = 5
        l, r, top, bot = math.max(0, l - pad), math.min(W, r + pad), math.max(0, top - pad), math.min(H, bot + pad)
        local d = t.dim
        d[1]:ClearAllPoints(); d[1]:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 0); d[1]:SetPoint("BOTTOMRIGHT", t, "TOPRIGHT", 0, -top)
        d[2]:ClearAllPoints(); d[2]:SetPoint("TOPLEFT", t, "TOPLEFT", 0, -bot); d[2]:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 0, 0)
        d[3]:ClearAllPoints(); d[3]:SetPoint("TOPLEFT", t, "TOPLEFT", 0, -top); d[3]:SetPoint("BOTTOMRIGHT", t, "TOPLEFT", l, -bot)
        d[4]:ClearAllPoints(); d[4]:SetPoint("TOPLEFT", t, "TOPLEFT", r, -top); d[4]:SetPoint("BOTTOMRIGHT", t, "TOPRIGHT", 0, -bot)
        local e = t.edge
        e[1]:ClearAllPoints(); e[1]:SetPoint("TOPLEFT", t, "TOPLEFT", l, -top); e[1]:SetSize(r - l, 2)
        e[2]:ClearAllPoints(); e[2]:SetPoint("TOPLEFT", t, "TOPLEFT", l, -bot + 2); e[2]:SetSize(r - l, 2)
        e[3]:ClearAllPoints(); e[3]:SetPoint("TOPLEFT", t, "TOPLEFT", l, -top); e[3]:SetSize(2, bot - top)
        e[4]:ClearAllPoints(); e[4]:SetPoint("TOPLEFT", t, "TOPLEFT", r - 2, -top); e[4]:SetSize(2, bot - top)
        -- 말풍선 글
        b.title:SetText(st[2]); b.body:SetText(st[3])
        local bh = 14 + 20 + 7 + math.ceil(b.body:GetStringHeight() or 40) + 48
        b:SetHeight(math.max(118, bh))
        for k, dt in ipairs(b.dots) do
            if k == i then dt:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1) else dt:SetVertexColor(0.35, 0.27, 0.26, 1) end
        end
        b.prev:SetShown(i > 1)
        if b.next.SetLabel then b.next:SetLabel(i == #TOUR and "알겠어!" or "다음") end
        -- 자리: 길쭉한 곳(왼쪽 지역 · 퀘 목록)은 옆에, 나머지는 아래(자리 없으면 위)에. 토끼는 말풍선 왼쪽
        b:ClearAllPoints(); t.bun:ClearAllPoints()
        local bw = b:GetWidth()
        if bot - top > 300 then
            local x = r + 96
            if x + bw > W - 10 then x = l - bw - 20 end
            b:SetPoint("TOPLEFT", t, "TOPLEFT", x, -(top + 60))
        elseif H - bot > b:GetHeight() + 24 then
            b:SetPoint("TOPLEFT", t, "TOPLEFT", math.max(96, math.min(W - bw - 16, l + 40)), -(bot + 16))
        else
            b:SetPoint("BOTTOMLEFT", t, "TOPLEFT", math.max(96, math.min(W - bw - 16, l + 40)), -(top - 16))
        end
        t.bun:SetPoint("RIGHT", b, "LEFT", -12, -10)
        t.bunAnim:Play()
    end
    board.tour = t
    t:Hide()
    return t
end
StartTour = function()
    if not board then return end
    MakeTour()
    board.tour:Show()
    board.tour.Go(1)
end

local function ToggleBoard()
    MakeBoard()
    board:SetShown(not board:IsShown())
    if board:IsShown() then AutoRoute() end   -- 토끼 자동이면 열 때마다 지금 상태로 다시 짜요
end

----------------------------------------------------------------------
-- 키 나누기: L = Leel Quest 퀘판만, M = 세계 지도만 (퀘스트 목록 칸 없이)
--   Shift+L · Shift+M = 원래 블리자드 퀘스트 목록이 붙은 지도
--   단축키는 전투 중엔 못 바꿔서, 전투가 끝나면 적용해요
----------------------------------------------------------------------
do
local keyOwner = CreateFrame("Frame")
local lqBtn = CreateFrame("Button", "LeelQuestToggleButton", UIParent)
lqBtn:SetScript("OnClick", function() ToggleBoard() end)
-- Shift+L · Shift+M: 원래 퀘스트 목록이 붙은 지도 (이 단추로 열 때만 목록 칸을 둬요)
local wantQuestLog = false
local qlBtn = CreateFrame("Button", "LeelQuestOrigLogButton", UIParent)
qlBtn:SetScript("OnClick", function()
    wantQuestLog = true
    if ToggleQuestLog then ToggleQuestLog() elseif ToggleWorldMap then ToggleWorldMap() end
end)
local function ApplyKeys()
    if not DB then return end
    if InCombatLockdown() then keyOwner.pending = true return end
    keyOwner.pending = nil
    keyOwner.lastApply = GetTime()
    ClearOverrideBindings(keyOwner)
    local function Keys(action)
        local t = {}
        if GetBindingKey then for _, k in ipairs({ GetBindingKey(action) }) do if k then t[#t + 1] = k end end end
        return t
    end
    local shifted = {}
    local function Shift(k)
        if k:find("SHIFT%-") or shifted[k] then return end
        shifted[k] = true
        SetOverrideBindingClick(keyOwner, false, "SHIFT-" .. k, "LeelQuestOrigLogButton")
    end
    if DB.lKey ~= false then
        for _, k in ipairs(Keys("TOGGLEQUESTLOG")) do
            SetOverrideBindingClick(keyOwner, false, k, "LeelQuestToggleButton")
            Shift(k)
        end
    end
    if DB.mapOnly ~= false then
        for _, k in ipairs(Keys("TOGGLEWORLDMAP")) do Shift(k) end
    end
end
_G.LeelQuestApplyKeys = ApplyKeys

-- M 지도: 퀘스트 목록 칸 접기 (Shift+L · Shift+M 으로 연 때만 펼쳐 둬요)
local function CloseSidePanel()
    if InCombatLockdown() then return end
    local W = _G.WorldMapFrame
    -- 이미 접혀 있으면 그대로
    if W.IsSidePanelShown then
        local ok, shown = pcall(W.IsSidePanelShown, W)
        if ok and not shown then return end
    end
    -- 지도 창 크기까지 같이 줄어드는 방법만 써요 (칸만 숨기면 오른쪽이 빈 채로 남아요)
    local tries = {
        function()
            local t = W.SidePanelToggle
            local cb = t and t.CloseButton
            if not (cb and cb:IsShown()) then error("no") end
            cb:Click()
        end,
        function()
            if not W.IsSidePanelShown then error("no") end   -- 열려 있는 걸 확인할 수 있을 때만 (거꾸로 열지 않게)
            W:HandleUserActionToggleSidePanel()
        end,
        function() W:HandleUserActionCloseSidePanel() end,
        function() QuestMapFrame_Close() end,
    }
    for _, f in ipairs(tries) do if pcall(f) then return end end
end
local mapHooked = false
local function HookMap()
    local W = _G.WorldMapFrame
    if mapHooked or not W then return end
    mapHooked = true
    local function Check()
        if DB and DB.mapOnly ~= false and not wantQuestLog and W:IsShown() then CloseSidePanel() end
    end
    -- 게임이 열면서 조금 늦게 퀘스트 자세히 칸을 펼칠 때가 있어서 두 번 봐요
    W:HookScript("OnShow", function() C_Timer.After(0, Check); C_Timer.After(0.15, Check) end)
    W:HookScript("OnHide", function() wantQuestLog = false end)
end

local keyEv = CreateFrame("Frame")
keyEv:RegisterEvent("PLAYER_LOGIN")
keyEv:RegisterEvent("PLAYER_REGEN_ENABLED")
keyEv:RegisterEvent("UPDATE_BINDINGS")
keyEv:SetScript("OnEvent", function(_, e)
    if e == "PLAYER_LOGIN" then
        C_Timer.After(1, function() ApplyKeys(); HookMap() end)
    elseif e == "PLAYER_REGEN_ENABLED" then
        if keyOwner.pending then ApplyKeys() end
    elseif e == "UPDATE_BINDINGS" then
        -- 우리가 키를 바꿀 때도 이 신호가 와요: 바로 뒤에 온 건 무시 (끝없이 돌지 않게)
        if keyOwner.lastApply and GetTime() - keyOwner.lastApply < 1.5 then return end
        if not keyOwner.applying then
            keyOwner.applying = true
            C_Timer.After(0.2, function() ApplyKeys(); keyOwner.applying = nil end)
        end
    end
end)
end

----------------------------------------------------------------------
-- 따라가기 창 (르엘 UI 퀘스트 목록 "르엘 퀘스트 판" 자리 = ForgLevelingFrame)
----------------------------------------------------------------------
local trk

-- 퀘스트 템 바로 쓰기 단추(게임 보호 단추)가 목록 줄에 붙어 있어서, 전투 중엔 목록 창 높이를 못 바꿔요
--   → 전투 중엔 높이를 기억만 했다가 전투가 끝나면 맞춰요
ns.TrkH = function(h)
    if not trk then return end
    if InCombatLockdown() then
        trk.pendH = h
        if not trk.pendEv then
            trk.pendEv = CreateFrame("Frame")
            trk.pendEv:RegisterEvent("PLAYER_REGEN_ENABLED")
            trk.pendEv:SetScript("OnEvent", function() if trk.pendH then local x = trk.pendH; trk.pendH = nil; trk:SetHeight(x) end end)
        end
        return
    end
    trk.pendH = nil
    trk:SetHeight(h)
end
local NearTurnins, Toast, NearToast   -- 아래에서 채워요
local MAXQ = 8                 -- 한 번에 보이는 퀘 수 (손잡이로 길이를 정하면 그만큼)
local YEL = { 0.945, 0.851, 0.541 }

-- 퀘스트 일지에서 그 퀘 열기 (게임 판마다 창이 달라서 되는 방법을 차례로)
-- 추적창 Shift+클릭: Leel Quest 판을 열고 그 퀘를 펼쳐서 보여줘요 (지역 칸도 그 퀘 지역으로)
local function OpenQuestDetail(e)
    if not (e and e.id) then return end
    MakeBoard()
    if not board:IsShown() then board:Show(); AutoRoute() end
    if board.sb and (board.sb:GetText() or "") ~= "" then board.sb:SetText("") end
    zoneSel = ZoneKey(e)
    board.offset = 0
    board.expanded = e.id
    RefreshBoard()
    for i, it in ipairs(board.items or {}) do
        if it.e and it.e.id == e.id then board.offset = math.max(0, i - 2); break end
    end
    board.expanded = e.id
    RefreshBoard()
end
local function ShowQuest(e)
    if not e then return end
    -- Leel Quest가 퀘스트 창을 대신하면: 세계 지도(퀘 목록 칸 없이)를 그 퀘 지역으로 열고,
    -- 퀘 자리에 분홍 링이 콩콩 (블리자드 추적창처럼). 같은 퀘를 다시 누르면 지도 닫기
    if DB and DB.lKey ~= false and e.id and _G.WorldMapFrame then
        local W = WorldMapFrame
        local f = W.leelFocus
        if W:IsShown() and f and f.id == e.id and GetTime() - f.t < 30 then
            if HideUIPanel then HideUIPanel(W) else W:Hide() end
            return
        end
        if not W:IsShown() then
            if ToggleWorldMap then pcall(ToggleWorldMap) elseif ShowUIPanel then pcall(ShowUIPanel, W) end
        end
        local zid = ZoneIdByName(ZoneKey(e))
        if zid and W.SetMapID then pcall(W.SetMapID, W, zid) end
        W.leelFocus = { id = e.id, t = GetTime() }
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID, e.id) end
        return
    end
    if InCombatLockdown() then return end
    local id = e.id
    -- 1) 지도 옆 퀘스트 일지 (최신 창)
    if id and QuestMapFrame_OpenToQuestDetails then
        if pcall(QuestMapFrame_OpenToQuestDetails, id) then return end
    end
    -- 2) 클래식 퀘스트 일지: 줄 번호를 지금 다시 찾아서 (퀘가 늘거나 줄면 번호가 바뀜)
    local idx = e.index
    if id then
        if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
            local ok, i = pcall(C_QuestLog.GetLogIndexForQuestID, id); if ok and i then idx = i end
        elseif GetQuestLogIndexByID then
            local ok, i = pcall(GetQuestLogIndexByID, id); if ok and i and i > 0 then idx = i end
        end
    end
    local frame = _G.QuestLogFrame
    if frame and idx then
        if not frame:IsShown() then
            if ShowUIPanel then pcall(ShowUIPanel, frame) else frame:Show() end
            if not frame:IsShown() and ToggleQuestLog then pcall(ToggleQuestLog) end
        end
        if QuestLog_SetSelection then pcall(QuestLog_SetSelection, idx)
        elseif SelectQuestLogEntry then pcall(SelectQuestLogEntry, idx) end
        if QuestLog_Update then pcall(QuestLog_Update) end
        if QuestLog_UpdateQuestDetails then pcall(QuestLog_UpdateQuestDetails) end
        -- 목록에서 그 줄이 보이게 스크롤
        local sf = _G.QuestLogListScrollFrame
        if sf and FauxScrollFrame_SetOffset and QUESTS_DISPLAYED then
            local off = math.max(0, idx - math.floor(QUESTS_DISPLAYED / 2))
            pcall(FauxScrollFrame_SetOffset, sf, off)
            if sf.ScrollBar then pcall(sf.ScrollBar.SetValue, sf.ScrollBar, off * (QUESTLOG_QUEST_HEIGHT or 16)) end
            if QuestLog_Update then pcall(QuestLog_Update) end
        end
        return
    end
    -- 3) 마지막: 그냥 퀘스트 일지 열기
    if id and C_QuestLog and C_QuestLog.SetSelectedQuest then pcall(C_QuestLog.SetSelectedQuest, id) end
    if ToggleQuestLog then pcall(ToggleQuestLog) end
end
-- 퀘판 펼침 [지도] 단추: Leel Quest 설정과 상관없이 세계 지도를 그 퀘 지역으로 + 분홍 고리
_G.LeelQuestMapTo = function(e)
    if not (e and _G.WorldMapFrame) then return end
    local W = WorldMapFrame
    if not W:IsShown() then
        if ToggleWorldMap then pcall(ToggleWorldMap) elseif ShowUIPanel then pcall(ShowUIPanel, W) end
    end
    local zid = ZoneIdByName(ZoneKey(e))
    if zid and W.SetMapID then pcall(W.SetMapID, W, zid) end
    W.leelFocus = { id = e.id, t = GetTime() }
    if e.id and C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID, e.id) end
end

-- 당근 게이지 링 (G안): 링이 가까워질수록 주황으로 차오르고, 안의 당근이 가야 할 방향을 가리켜요
--   반쪽 링 두 장을 각각 왼쪽/오른쪽 반만 보이는 틀 안에서 돌려서 시계 방향으로 채워요
local FLM = "Interface\\AddOns\\ForgLeveling\\media\\"
local CARROT = { 1, 0.604, 0.235 }
local function NavRing(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    local edge = f:CreateTexture(nil, "BACKGROUND", nil, 0); edge:SetTexture(MEDIA .. "circle")
    edge:SetPoint("TOPLEFT", -1.5, 1.5); edge:SetPoint("BOTTOMRIGHT", 1.5, -1.5); edge:SetVertexColor(0, 0, 0, 0.85)
    local track = f:CreateTexture(nil, "BACKGROUND", nil, 1); track:SetTexture(FLM .. "nav_ring"); track:SetAllPoints()
    track:SetVertexColor(0.227, 0.169, 0.157, 1)
    local function Half(right)
        local c = CreateFrame("Frame", nil, f)
        if right then c:SetPoint("TOPLEFT", f, "TOP", 0, 0); c:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
        else c:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0); c:SetPoint("BOTTOMRIGHT", f, "BOTTOM", 0, 0) end
        local okClip = pcall(c.SetClipsChildren, c, true)
        local t = c:CreateTexture(nil, "ARTWORK"); t:SetTexture(FLM .. "nav_half")
        t:SetSize(size, size); t:SetPoint("CENTER", f, "CENTER", 0, 0)
        t:SetVertexColor(CARROT[1], CARROT[2], CARROT[3], 1)
        return c, t, okClip
    end
    f.cR, f.tR, f.clip = Half(true)
    f.cL, f.tL = Half(false)
    local inner = CreateFrame("Frame", nil, f); inner:SetAllPoints(); inner:SetFrameLevel(f:GetFrameLevel() + 5)
    local disc = inner:CreateTexture(nil, "BACKGROUND"); disc:SetTexture(MEDIA .. "circle")
    disc:SetPoint("TOPLEFT", 3.5, -3.5); disc:SetPoint("BOTTOMRIGHT", -3.5, 3.5); disc:SetVertexColor(0.125, 0.094, 0.086, 1)
    f.carrot = inner:CreateTexture(nil, "ARTWORK"); f.carrot:SetTexture(FLM .. "nav_carrot")
    f.carrot:SetSize(size * 0.62, size * 0.62); f.carrot:SetPoint("CENTER", 0, 0)
    function f:SetProgress(p)
        p = math.max(0, math.min(1, p or 0))
        if not self.clip then self.cR:Hide(); self.cL:Hide(); return end   -- 잘라 보이기가 안 되면 빈 링만
        local tau = math.pi * 2
        if p <= 0.5 then
            self.tR:SetRotation(-p * tau); self.cR:SetShown(p > 0); self.cL:Hide()
        else
            self.tR:SetRotation(-math.pi); self.cR:Show()
            self.tL:SetRotation(math.pi - (p - 0.5) * tau); self.cL:Show()
        end
    end
    f:SetProgress(0)
    return f
end

-- 파티원 얼굴 + 진행 고리 (B안): 직업 색 동그라미 + 이름 첫 글자, 둘레 초록 고리 = 그 사람 진행률
local GREEN = { 0.56, 0.91, 0.6 }
local function FaceRing(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(20, 20)
    local edge = f:CreateTexture(nil, "BACKGROUND", nil, 0); edge:SetTexture(MEDIA .. "circle")
    edge:SetPoint("TOPLEFT", -1, 1); edge:SetPoint("BOTTOMRIGHT", 1, -1); edge:SetVertexColor(0, 0, 0, 0.85)
    local track = f:CreateTexture(nil, "BACKGROUND", nil, 1); track:SetTexture(FLM .. "nav_ring"); track:SetAllPoints()
    track:SetVertexColor(0.227, 0.169, 0.157, 1)
    f.track = track
    local function Half(right)
        local c = CreateFrame("Frame", nil, f)
        if right then c:SetPoint("TOPLEFT", f, "TOP", 0, 0); c:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
        else c:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0); c:SetPoint("BOTTOMRIGHT", f, "BOTTOM", 0, 0) end
        local okClip = pcall(c.SetClipsChildren, c, true)
        local t = c:CreateTexture(nil, "ARTWORK"); t:SetTexture(FLM .. "nav_half")
        t:SetSize(20, 20); t:SetPoint("CENTER", f, "CENTER", 0, 0)
        t:SetVertexColor(GREEN[1], GREEN[2], GREEN[3], 1)
        return c, t, okClip
    end
    f.cR, f.tR, f.clip = Half(true)
    f.cL, f.tL = Half(false)
    local inner = CreateFrame("Frame", nil, f); inner:SetAllPoints(); inner:SetFrameLevel(f:GetFrameLevel() + 5)
    f.disc = inner:CreateTexture(nil, "ARTWORK"); f.disc:SetTexture(MEDIA .. "circle")
    f.disc:SetPoint("TOPLEFT", 3, -3); f.disc:SetPoint("BOTTOMRIGHT", -3, 3)
    f.fs = Font(inner, 9.5, P.ink); f.fs:SetPoint("CENTER", 0, 0); f.fs:SetShadowColor(0, 0, 0, 0)
    function f:SetProgress(p)
        if p == nil then self.cR:Hide(); self.cL:Hide(); self.track:SetVertexColor(0.35, 0.3, 0.28, 1) return end
        self.track:SetVertexColor(0.227, 0.169, 0.157, 1)
        p = math.max(0, math.min(1, p))
        if not self.clip then self.cR:Hide(); self.cL:Hide(); return end
        local tau = math.pi * 2
        if p <= 0.5 then
            self.tR:SetRotation(-p * tau); self.cR:SetShown(p > 0); self.cL:Hide()
        else
            self.tR:SetRotation(-math.pi); self.cR:Show()
            self.tL:SetRotation(math.pi - (p - 0.5) * tau); self.cL:Show()
        end
    end
    f:EnableMouse(true)
    f:SetScript("OnEnter", function(self)
        local m, e = self.m, self.e
        if not (m and e) then return end
        local c = ns.PQ.ClassCol(m.cls)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        local cname = m.unit and UnitClass(m.unit)
        if cname and issecretvalue and issecretvalue(cname) then cname = nil end
        ns.T.Set(GameTooltip, m.name .. (cname and ("  |cff9a8a86" .. cname .. "|r") or ""), c[1], c[2], c[3])
        local p, list = ns.PQ.Ratio(m, e.id)
        if p == nil then
            ns.T.Add(GameTooltip, "같은 퀘를 하고 있어요", 0.85, 0.85, 0.85)
            ns.T.Add(GameTooltip, "진행 숫자는 상대도 르엘 UI일 때만 보여요", 0.6, 0.6, 0.6, true)
        elseif p >= 1 and #list == 0 then
            ns.T.Add(GameTooltip, "다 했어요 · 반납만 남았어요", GREEN[1], GREEN[2], GREEN[3])
        else
            local k = 0
            for _, o in ipairs(e.objs or {}) do
                if o.have and o.need then
                    k = k + 1
                    local pr = list[k]
                    if pr then
                        local done = pr[1] >= pr[2]
                        ns.T.Dbl(GameTooltip, o.text or "", pr[1] .. "/" .. pr[2], 0.85, 0.85, 0.85,
                            done and GREEN[1] or 1, done and GREEN[2] or 1, done and GREEN[3] or 1)
                    end
                end
            end
            ns.T.Add(GameTooltip, ns.T("전체 %d%%"):format(math.floor(p * 100 + 0.5)), 0.6, 0.6, 0.6)
        end
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return f
end

local function MakeRow(i)
    local r = CreateFrame("Button", nil, trk)
    r:SetHeight(20)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    -- 번호 (분홍 동그라미, 보고할 퀘는 노란 ?)
    r.n = CreateFrame("Frame", nil, r); r.n:SetSize(20, 20); r.n:SetPoint("TOPLEFT", 0, 0)
    r.glow = r.n:CreateTexture(nil, "BACKGROUND"); r.glow:SetTexture(MEDIA .. "circle")
    r.glow:SetPoint("TOPLEFT", -4, 4); r.glow:SetPoint("BOTTOMRIGHT", 4, -4)
    r.glow:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 0.35)
    r.edge = r.n:CreateTexture(nil, "BORDER"); r.edge:SetTexture(MEDIA .. "circle"); r.edge:SetAllPoints(); r.edge:SetVertexColor(0, 0, 0, 0.8)
    r.disc = r.n:CreateTexture(nil, "ARTWORK"); r.disc:SetTexture(MEDIA .. "circle")
    r.disc:SetPoint("TOPLEFT", 1.5, -1.5); r.disc:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
    r.nt = Num(r.n, 13, P.ink); r.nt:SetPoint("CENTER", 0, 0); r.nt:SetShadowColor(0, 0, 0, 0)
    r.qi = r.n:CreateTexture(nil, "OVERLAY"); r.qi:SetTexture(MEDIA .. "q_turnin"); r.qi:SetAllPoints(); r.qi:Hide()
    r.title = Font(r, 15, P.tx); r.title:SetPoint("TOPLEFT", 28, -1); r.title:SetJustifyH("LEFT"); r.title:SetWordWrap(false)
    r.title:SetShadowColor(0, 0, 0, 1); r.title:SetShadowOffset(1, -1)

    -- 난이도 작은 알약 (쉬움 · 보통 · 어려움 · 파티)
    r.diff = MakeChip(r); r.diff:SetHeight(16); r.diff:SetPoint("LEFT", r.title, "RIGHT", 6, 0)
    -- 지금 퀘: 줄 오른쪽 끝에 당근 링 + 거리
    r.dist = Num(r, 16, { 1, 0.945, 0.957 }); r.dist:SetPoint("RIGHT", r, "TOPRIGHT", -2, -10); r.dist:SetJustifyH("LEFT")
    r.dist:SetWidth(40)       -- 폭 고정: 숫자 길이가 바뀌어도 링이 안 흔들려요
    r.dist:SetShadowColor(0, 0, 0, 1); r.dist:SetShadowOffset(1, -1)
    -- "여기" 같은 한글은 숫자 글씨체(Barlow)에 없어서 네모로 나와요: 한글용 글씨를 따로 겹쳐 둬요
    r.distKo = Font(r, 14, CARROT); r.distKo:SetPoint("LEFT", r.dist, "LEFT", 0, 0)
    r.distKo:SetShadowColor(0, 0, 0, 1); r.distKo:SetShadowOffset(1, -1); r.distKo:Hide()
    r.ring = NavRing(r, 28); r.ring:SetPoint("RIGHT", r.dist, "LEFT", -5, 0)
    r.arrow = r.ring.carrot
    -- 목표 달성 반짝: 왼쪽 초록 띠 + 오른쪽으로 옅어지는 초록 판
    r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetTexture(WHITE)
    r.hl:SetPoint("TOPLEFT", -6, 3); r.hl:SetPoint("BOTTOMRIGHT", 0, 2)
    if not pcall(function()
        r.hl:SetGradient("HORIZONTAL", CreateColor(0.227, 0.51, 0.275, 0.45), CreateColor(0.227, 0.51, 0.275, 0))
    end) then r.hl:SetVertexColor(0.227, 0.51, 0.275, 0.25) end
    r.hlBar = r:CreateTexture(nil, "BORDER"); r.hlBar:SetTexture(WHITE); r.hlBar:SetWidth(3)
    r.hlBar:SetPoint("TOPLEFT", r.hl, "TOPLEFT", 0, 0); r.hlBar:SetPoint("BOTTOMLEFT", r.hl, "BOTTOMLEFT", 0, 0)
    r.hlBar:SetVertexColor(0.56, 0.86, 0.61, 1)
    r.hl:Hide(); r.hlBar:Hide()
    -- 반납 상자 (같은 NPC 반납을 한 줄로 묶을 때): 노란 둥근 판
    -- (A안) 테두리 없이 왼쪽 노란 줄 + 오른쪽으로 옅어지는 어두운 판 (목표 달성 반짝과 같은 모양)
    r.boxF = CreateFrame("Frame", nil, r)
    r.boxF:SetPoint("TOPLEFT", -6, 3); r.boxF:SetPoint("BOTTOMRIGHT", 0, 2)
    r.boxF:SetFrameLevel(math.max(0, r:GetFrameLevel() - 1))
    r.boxFill = r.boxF:CreateTexture(nil, "BACKGROUND"); r.boxFill:SetTexture(WHITE); r.boxFill:SetAllPoints()
    function r.boxF:Paint(hot)
        local a1, a2 = hot and 0.88 or 0.78, hot and 0.3 or 0.18
        local c = hot and { 0.235, 0.172, 0.078 } or { 0.11, 0.08, 0.063 }
        if not pcall(function()
            r.boxFill:SetGradient("HORIZONTAL", CreateColor(c[1], c[2], c[3], a1), CreateColor(c[1], c[2], c[3], a2))
        end) then r.boxFill:SetVertexColor(c[1], c[2], c[3], (a1 + a2) / 2) end
        r.boxBar:SetVertexColor(0.945, 0.851, 0.541, hot and 1 or 0.75)
    end
    r.boxBar = r.boxF:CreateTexture(nil, "BORDER"); r.boxBar:SetTexture(WHITE); r.boxBar:SetWidth(3)
    r.boxBar:SetPoint("TOPLEFT"); r.boxBar:SetPoint("BOTTOMLEFT")
    r.boxF:Hide()
    -- 완료 토끼 도장 (작게, 반납할 때까지 이름 옆에)
    r.stamp = r:CreateTexture(nil, "OVERLAY", nil, 2)
    r.stamp:SetTexture(FLM .. "stamp"); r.stamp:SetSize(20, 20)
    r.stamp:SetPoint("LEFT", r.diff, "RIGHT", 4, 0)
    pcall(r.stamp.SetRotation, r.stamp, -0.21)
    r.stamp:Hide()
    r.objs = {}
    r:SetScript("OnClick", function(self, btn)
        local e = self.e
        if not e then return end
        if btn == "RightButton" then
            -- 오른쪽 클릭: 이번 길에서 빼기 (퀘스트 포기는 고르기 판에서) · 반납 상자면 상자째
            for _, ge in ipairs(self.group or {}) do Sel()[ge.id] = nil end
            Sel()[e.id] = nil
            CDB.route = BuildOrder()
            Print(e.title .. " 를 이번 길에서 뺐어요.")
            RefreshTracker(); RefreshBoard()
        elseif IsShiftKeyDown() then
            -- 채팅 입력 중이면 예전처럼 퀘 링크 넣기, 아니면 그 퀘 자세히 보기
            local eb = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
            if eb and ChatEdit_InsertLink and GetQuestLink then
                local ok, link = pcall(GetQuestLink, e.id); if ok and link then ChatEdit_InsertLink(link) end
            else
                OpenQuestDetail(e)
            end
        else
            ShowQuest(e)
        end
    end)
    r:SetScript("OnEnter", function(self)
        if not self.e then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        ns.T.Set(GameTooltip, self.e.title, 1, 0.84, 0.88)
        local _, _, src = QuestPos(self.e, PlayerMap())
        ns.T.Add(GameTooltip, "위치: " .. SRC[src or "none"], 0.8, 0.8, 0.8)
        ns.T.Add(GameTooltip, "클릭: 지도에서 위치 · Shift+클릭: 자세히 보기", 0.75, 0.75, 0.75)
        ns.T.Add(GameTooltip, "오른쪽 클릭: 이번 길에서 빼기", 0.75, 0.75, 0.75)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    trk.rows[i] = r
    return r
end

local function ObjLine(r, j)
    local fs = r.objs[j]
    if not fs then
        fs = Font(r, 12, DIM); fs:SetJustifyH("LEFT"); fs:SetWordWrap(true); fs:SetNonSpaceWrap(true); fs:SetSpacing(2); if fs.SetMaxLines then fs:SetMaxLines(4) end
        fs:SetShadowColor(0, 0, 0, 1); fs:SetShadowOffset(1, -1)
        fs.strike = r:CreateTexture(nil, "OVERLAY"); fs.strike:SetTexture(WHITE); fs.strike:SetHeight(1.5)
        fs.strike:SetVertexColor(0.56, 0.86, 0.61, 0.9); fs.strike:Hide()
        r.objs[j] = fs
    end
    return fs
end

local function MakeTracker()
    trk = CreateFrame("Frame", "ForgLevelingFrame", UIParent)
    trk:SetSize(DB.trkW or 290, 60)
    -- 자리는 항상 "왼쪽 위 모서리" 기준으로 저장 → 접거나 길이가 바뀌어도 위쪽이 그 자리에 그대로
    function trk.SavePos()
        local us, ts = UIParent:GetEffectiveScale(), trk:GetEffectiveScale()
        local l, t = trk:GetLeft(), trk:GetTop()
        if not (l and t) then return end
        l, t = l * ts / us, t * ts / us
        DB.trkPos = { "TOPLEFT", "BOTTOMLEFT", math.floor(l + 0.5), math.floor(t + 0.5) }
        trk:ClearAllPoints()
        local k = trk:GetScale() or 1
        trk:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", DB.trkPos[3] / k, DB.trkPos[4] / k)
    end
    trk:SetScale(DB.trkScale or 1)   -- 허브 > 퀘스트 목록 > 창 크기
    trk:SetFrameStrata("MEDIUM")
    trk:SetClampedToScreen(true)
    trk:SetMovable(true)
    trk.rows = {}
    trk.offset = 0

    -- 머리: Leel Quest  3 / 11  [−]   (머리를 끌면 옮겨져요)
    local head = CreateFrame("Frame", nil, trk)
    head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT"); head:SetHeight(28)
    head:EnableMouse(true); head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() trk:StartMoving() end)
    head:SetScript("OnDragStop", function()
        trk:StopMovingOrSizing()
        trk.SavePos()
    end)
    head:SetScript("OnMouseUp", function(_, b) if b == "RightButton" then ToggleBoard() end end)
    -- 토끼 마크 (누르면 고르기 판)
    local bun = CreateFrame("Button", nil, head); bun:SetSize(26, 26); bun:SetPoint("LEFT", 0, 0)
    local bg = bun:CreateTexture(nil, "BACKGROUND"); bg:SetTexture(MEDIA .. "circle")
    bg:SetPoint("TOPLEFT", -1.5, 1.5); bg:SetPoint("BOTTOMRIGHT", 1.5, -1.5); bg:SetVertexColor(0, 0, 0, 0.8)
    local bd = bun:CreateTexture(nil, "BORDER"); bd:SetTexture(MEDIA .. "circle"); bd:SetAllPoints()
    bd:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
    local bi = bun:CreateTexture(nil, "ARTWORK"); bi:SetTexture(MEDIA .. "bunny"); bi:SetAllPoints()
    local bh = bun:CreateTexture(nil, "HIGHLIGHT"); bh:SetTexture(MEDIA .. "circle"); bh:SetAllPoints()
    bh:SetVertexColor(1, 1, 1, 0.25); bh:SetBlendMode("ADD")
    bun:SetScript("OnClick", ToggleBoard)
    bun:RegisterForDrag("LeftButton")
    bun:SetScript("OnDragStart", function() trk:StartMoving() end)
    bun:SetScript("OnDragStop", function()
        trk:StopMovingOrSizing()
        trk.SavePos()
    end)
    bun:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); ns.T.Set(GameTooltip, "Leel Quest")
        ns.T.Add(GameTooltip, "클릭: 고르기 판 · 끌기: 창 옮기기", 0.8, 0.8, 0.8); GameTooltip:Show()
    end)
    bun:SetScript("OnLeave", function() GameTooltip:Hide() end)
    trk.title = Font(head, 17, P.acc); trk.title:SetPoint("LEFT", bun, "RIGHT", 7, 0); trk.title:SetText("Leel Quest")
    trk.title:SetShadowColor(0, 0, 0, 1)
    trk.count = Font(head, 12, P.tx2); trk.count:SetPoint("LEFT", trk.title, "RIGHT", 8, -1)
    trk.count:SetShadowColor(0, 0, 0, 1)
    local mini = CreateFrame("Button", nil, head); mini:SetSize(18, 18); mini:SetPoint("RIGHT", 0, 0)
    RR(mini, 4, { 0.114, 0.082, 0.078, 0.6 }, "BACKGROUND", 0, 0)
    local me = RR(mini, 4, P.acc, "BACKGROUND", -1, -1)
    local mt = mini:CreateTexture(nil, "ARTWORK"); mt:SetTexture(WHITE); mt:SetSize(9, 2); mt:SetPoint("CENTER")
    mt:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
    local mv = mini:CreateTexture(nil, "ARTWORK"); mv:SetTexture(WHITE); mv:SetSize(2, 9); mv:SetPoint("CENTER")
    mv:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
    trk.miniV = mv
    mini:SetScript("OnClick", function() DB.trkFold = not DB.trkFold; RefreshTracker() end)
    mini:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); ns.T.Set(GameTooltip, DB.trkFold and "펼치기" or "접기")
        ns.T.Add(GameTooltip, "머리를 끌면 옮기기 · 오른쪽 클릭: 고르기 판", 0.75, 0.75, 0.75); GameTooltip:Show()
    end)
    mini:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- 자동 퀘스트 스위치 (A안: "자동" 글자 + 허브와 같은 분홍 스위치 · 르엘 UI "퀘스트 자동" 전체 스위치)
    local L0 = _G.LeelUI
    if L0 and L0.QuestDB then
        local auto = CreateFrame("Button", nil, head); auto:SetSize(62, 18); auto:SetPoint("RIGHT", mini, "LEFT", -8, 0)
        auto.track = CreateFrame("Frame", nil, auto); auto.track:SetSize(30, 16); auto.track:SetPoint("RIGHT", 0, 0)
        auto.tr = RR(auto.track, 8, P.acc, "BACKGROUND", 0, 0)
        auto.knob = auto.track:CreateTexture(nil, "ARTWORK"); auto.knob:SetTexture(MEDIA .. "circle"); auto.knob:SetSize(12, 12)
        auto.fs = Font(auto, 12, P.tx); auto.fs:SetPoint("RIGHT", auto.track, "LEFT", -5, 0); auto.fs:SetText(ns.T("자동"))
        auto.fs:SetShadowColor(0, 0, 0, 1)
        auto:SetWidth((auto.fs:GetStringWidth() or 24) + 36)
        function auto.Paint()
            local d0 = L0.QuestDB()
            local on = d0.on and d0.accept
            auto.knob:ClearAllPoints()
            if on then
                auto.knob:SetPoint("RIGHT", -2, 0); auto.knob:SetVertexColor(1, 1, 1, 1)
                auto.tr:SetColor(P.acc, 1)   -- 켜짐 = 분홍
                auto.fs:SetTextColor(P.tx[1], P.tx[2], P.tx[3])
            else
                auto.knob:SetPoint("LEFT", 2, 0); auto.knob:SetVertexColor(0.75, 0.7, 0.69, 1)
                auto.tr:SetColor({ 0.36, 0.34, 0.33 }, 1)   -- 꺼짐 = 회색
                auto.fs:SetTextColor(0.56, 0.5, 0.48)
            end
        end
        auto:SetScript("OnClick", function(self)
            local d = L0.QuestDB()
            if d.on and d.accept then d.on = false
            else d.on = true; d.accept = true; d.complete = true end   -- 켤 때는 받기 · 완료도 같이 켜요
            self.Paint()
            Print(d.on and "자동 퀘스트 켰어요 (말 걸면 받고 · 완료까지)" or "자동 퀘스트 껐어요 (직접 받고 완료해요)")
            if GameTooltip:GetOwner() == self then self:GetScript("OnEnter")(self) end
        end)
        auto:SetScript("OnEnter", function(self)
            local d0 = L0.QuestDB()
            local on = d0.on and d0.accept
            GameTooltip:SetOwner(self, "ANCHOR_LEFT"); ns.T.Set(GameTooltip, on and "자동 퀘스트 켜짐" or "자동 퀘스트 꺼짐")
            ns.T.Add(GameTooltip, "클릭: 켜기 · 끄기 (말 걸면 받기 · 완료)", 0.8, 0.8, 0.8)
            ns.T.Add(GameTooltip, "자세한 설정: 허브 > 퀘스트 자동", 0.6, 0.6, 0.6); GameTooltip:Show()
        end)
        auto:SetScript("OnLeave", function() GameTooltip:Hide() end)
        auto.Paint()
        trk.autoBtn = auto
    end
    local line = trk:CreateTexture(nil, "ARTWORK"); line:SetTexture(WHITE)
    line:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -2); line:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", 0, -2); line:SetHeight(1)
    line:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 0.35)
    trk.head = head

    -- 목표 달성 · 퀘스트 완료 띠 (A안): 머리 줄 바로 아래 얇은 띠, 3초 뒤 걷혀요 (접기 단추와 안 겹침)
    local gp = CreateFrame("Frame", nil, trk)
    gp:SetHeight(26)
    gp:SetFrameLevel(trk:GetFrameLevel() + 6)
    gp.fill, gp.edge = Plate(gp, 9, { 0.184, 0.353, 0.212, 0.94 }, { 0.56, 0.86, 0.61, 1 })
    gp.ck = gp:CreateTexture(nil, "ARTWORK"); gp.ck:SetSize(14, 14); gp.ck:SetPoint("LEFT", 8, 0)
    gp.fs = Font(gp, 13, { 0.9, 1, 0.91 }); gp.fs:SetPoint("LEFT", gp.ck, "RIGHT", 5, 0); gp.fs:SetShadowColor(0, 0, 0, 0)
    gp.sub = Font(gp, 11.5, { 0.9, 1, 0.91 }); gp.sub:SetPoint("LEFT", gp.fs, "RIGHT", 7, 0); gp.sub:SetPoint("RIGHT", gp, "RIGHT", -8, 0)
    gp.sub:SetJustifyH("LEFT"); gp.sub:SetWordWrap(false); gp.sub:SetShadowColor(0, 0, 0, 0); gp.sub:SetAlpha(0.8)
    function gp:Style(full)
        if full then
            if self.fill.SetColor then self.fill:SetColor({ P.acc[1], P.acc[2], P.acc[3], 0.97 }) end
            if self.edge.SetColor then self.edge:SetColor({ P.accHi[1], P.accHi[2], P.accHi[3], 1 }) end
            self.ck:SetTexture(FLM .. "stamp"); self.ck:SetSize(18, 18)
            self.fs:SetTextColor(P.ink[1], P.ink[2], P.ink[3]); self.sub:SetTextColor(P.ink[1], P.ink[2], P.ink[3])
        else
            if self.fill.SetColor then self.fill:SetColor({ 0.184, 0.353, 0.212, 0.94 }) end
            if self.edge.SetColor then self.edge:SetColor({ 0.56, 0.86, 0.61, 1 }) end
            self.ck:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready"); self.ck:SetSize(13, 13)
            self.fs:SetTextColor(0.9, 1, 0.91); self.sub:SetTextColor(0.9, 1, 0.91)
        end
    end
    gp:SetScript("OnUpdate", function(self, el)
        self.left = (self.left or 0) - el
        if self.left <= 0 then
            self:Hide()
            if RefreshTracker then RefreshTracker() end
            return
        end
        local age = (self.dur or 3) - self.left
        local a = math.min(1, age / 0.18)
        if self.left < 0.35 then a = self.left / 0.35 end
        self:SetAlpha(a)
    end)
    gp:Hide()
    trk.goal = gp

    -- 알림 띠 (새 지역 도착 · 새 퀘): 제목 바로 아래 분홍 띠, 8초 뒤 접혀요
    local band = CreateFrame("Frame", nil, trk)
    band:SetHeight(26)
    band:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -6); band:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", 0, -6)
    Plate(band, 9, { 0.114, 0.082, 0.078, 0.96 }, { P.acc[1], P.acc[2], P.acc[3], 0.75 })
    band.t = Font(band, 12.5, P.accHi); band.t:SetPoint("LEFT", 9, 0); band.t:SetJustifyH("LEFT"); band.t:SetWordWrap(false)
    band.s = Font(band, 12, P.tx); band.s:SetPoint("LEFT", band.t, "RIGHT", 7, 0); band.s:SetJustifyH("LEFT"); band.s:SetWordWrap(false)
    -- 띠 안에 맞는 작은 분홍 알약 단추
    local bb = CreateFrame("Button", nil, band)
    bb:SetHeight(18); bb:SetPoint("RIGHT", -5, 0)
    bb.bg = RR(bb, 9, P.acc, "ARTWORK", 0, 0)
    bb.fs = Font(bb, 11.5, P.ink); bb.fs:SetPoint("CENTER", 0, 0); bb.fs:SetShadowColor(0, 0, 0, 0)
    function bb:SetLabel(t)
        self.fs:SetText(t)
        local w = 0
        pcall(function() w = self.fs:GetStringWidth() end)
        if type(w) ~= "number" or w <= 0 then w = 40 end
        self:SetWidth(w + 18)
    end
    bb:SetScript("OnEnter", function(self) self.bg:SetColor(P.accHi) end)
    bb:SetScript("OnLeave", function(self) self.bg:SetColor(P.acc) end)
    bb:SetLabel("고르기")
    band.b = bb
    band.s:SetPoint("RIGHT", band.b, "LEFT", -6, 0)
    band:EnableMouse(true)
    band:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); ns.T.Set(GameTooltip, self.full1 or "", P.accHi[1], P.accHi[2], P.accHi[3])
        if self.full2 then ns.T.Add(GameTooltip, self.full2, 1, 1, 1, true) end
        ns.T.Add(GameTooltip, "오른쪽 클릭: 닫기", 0.7, 0.7, 0.7)
        GameTooltip:Show()
        self.hover = true
    end)
    band:SetScript("OnLeave", function(self) GameTooltip:Hide(); self.hover = false end)
    band:SetScript("OnMouseUp", function(self, btn) if btn == "RightButton" then self:Hide(); RefreshTracker() end end)
    band:SetScript("OnUpdate", function(self, el)
        if self.hover then return end
        self.left = (self.left or 0) - el
        if self.left <= 0 then self:Hide(); RefreshTracker() end
    end)
    band:Hide()
    trk.band = band

    -- 근처 반납 노란 띠 (누르면 그 퀘들을 길 맨 앞으로)
    local near = CreateFrame("Button", nil, trk)
    near:SetHeight(24)
    near:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -6); near:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", 0, -6)
    local nb = near:CreateTexture(nil, "BACKGROUND"); nb:SetTexture(WHITE); nb:SetAllPoints()
    nb:SetVertexColor(0.945, 0.851, 0.541, 0.2)
    if CreateColor then
        pcall(nb.SetGradient, nb, "HORIZONTAL", CreateColor(0.945, 0.851, 0.541, 0.32), CreateColor(0.945, 0.851, 0.541, 0.04))
    end
    local nl = near:CreateTexture(nil, "ARTWORK"); nl:SetTexture(WHITE); nl:SetWidth(3)
    nl:SetPoint("TOPLEFT"); nl:SetPoint("BOTTOMLEFT"); nl:SetVertexColor(0.945, 0.851, 0.541, 1)
    local nq = near:CreateTexture(nil, "ARTWORK"); nq:SetTexture(MEDIA .. "q_turnin"); nq:SetSize(18, 18); nq:SetPoint("LEFT", 8, 0)
    near.t = Font(near, 12.5, { 1, 0.95, 0.8 }); near.t:SetPoint("LEFT", nq, "RIGHT", 6, 0); near.t:SetJustifyH("LEFT"); near.t:SetWordWrap(false)
    near.t:SetPoint("RIGHT", -50, 0); near.t:SetShadowColor(0, 0, 0, 1)
    near.d = Num(near, 14, P.accHi); near.d:SetPoint("RIGHT", -6, 0)
    near:SetScript("OnClick", function() if trk.PullNear then trk.PullNear() end end)
    near:SetScript("OnEnter", function(self)
        local g = trk.nearG
        if not g then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); ns.T.Set(GameTooltip, g.npc .. " 에게 반납", 1, 0.95, 0.8)
        for _, e in ipairs(g.list) do ns.T.Add(GameTooltip, "· " .. e.title, 1, 1, 1) end
        ns.T.Add(GameTooltip, "누르면 길 맨 앞으로", 0.75, 0.75, 0.75)
        GameTooltip:Show()
    end)
    near:SetScript("OnLeave", function() GameTooltip:Hide() end)
    near:Hide()
    trk.near = near
    -- 던전 보고 모드 띠 (A안): 던전에서 나와도 다 깬 던전 퀘만, 다 보고하거나 ✕ 누를 때까지
    local dbd = CreateFrame("Frame", nil, trk)
    dbd:SetHeight(24)
    local dbg = dbd:CreateTexture(nil, "BACKGROUND"); dbg:SetTexture(WHITE); dbg:SetAllPoints()
    dbg:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 0.14)
    if CreateColor then
        pcall(dbg.SetGradient, dbg, "HORIZONTAL", CreateColor(P.acc[1], P.acc[2], P.acc[3], 0.26), CreateColor(P.acc[1], P.acc[2], P.acc[3], 0.04))
    end
    local dbl = dbd:CreateTexture(nil, "ARTWORK"); dbl:SetTexture(WHITE); dbl:SetWidth(3)
    dbl:SetPoint("TOPLEFT"); dbl:SetPoint("BOTTOMLEFT"); dbl:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
    local dbi = dbd:CreateTexture(nil, "ARTWORK"); dbi:SetTexture(FLM_ICONS .. "ic_dungeon"); dbi:SetSize(16, 16); dbi:SetPoint("LEFT", 8, 0)
    dbd.t = Font(dbd, 12.5, P.accHi); dbd.t:SetPoint("LEFT", dbi, "RIGHT", 6, 0); dbd.t:SetPoint("RIGHT", -52, 0)
    dbd.t:SetJustifyH("LEFT"); dbd.t:SetWordWrap(false); dbd.t:SetShadowColor(0, 0, 0, 1)
    local dx = CreateFrame("Button", nil, dbd); dx:SetSize(44, 18); dx:SetPoint("RIGHT", -4, 0)
    RR(dx, 6, { 0.114, 0.082, 0.078, 0.7 }, "BACKGROUND", 0, 0)
    dx.t = Font(dx, 11, P.tx2); dx.t:SetPoint("CENTER", 0, 0); dx.t:SetText("그만")
    dx:SetScript("OnClick", function() CDB.dunBack = nil; RefreshTracker() end)
    dx:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); ns.T.Set(GameTooltip, "던전 보고 모드 끝내기")
        ns.T.Add(GameTooltip, "원래 동선 목록으로 돌아가요", 0.75, 0.75, 0.75); GameTooltip:Show()
    end)
    dx:SetScript("OnLeave", function() GameTooltip:Hide() end)
    dbd:Hide()
    trk.dunBand = dbd
    -- 던전 준비 모드 (C안 · 르엘 던전 [받으러 가는 길] → [따라가기]): 그 던전 퀘를 다 받는 길 (연퀘 · 보고 포함)
    --   다 받으면 원래 목록으로 · [원래 목록]을 누르면 위에 작은 띠만 남아요
    local function SmallBtn(parent, text, w, fn)
        local b = CreateFrame("Button", nil, parent); b:SetSize(w, 18)
        RR(b, 6, { 0.114, 0.082, 0.078, 0.75 }, "BACKGROUND", 0, 0)
        b.t = Font(b, 11, P.tx2); b.t:SetPoint("CENTER", 0, 0); b.t:SetText(text)
        b:SetScript("OnClick", fn)
        return b
    end
    local function BandBG(f)
        local g = f:CreateTexture(nil, "BACKGROUND"); g:SetTexture(WHITE); g:SetAllPoints()
        g:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 0.14)
        if CreateColor then pcall(g.SetGradient, g, "HORIZONTAL", CreateColor(P.acc[1], P.acc[2], P.acc[3], 0.26), CreateColor(P.acc[1], P.acc[2], P.acc[3], 0.04)) end
        local l = f:CreateTexture(nil, "ARTWORK"); l:SetTexture(WHITE); l:SetWidth(3)
        l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT"); l:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
    end
    local pp = CreateFrame("Frame", nil, trk)
    local ph = CreateFrame("Frame", nil, pp); ph:SetHeight(56); ph:SetPoint("TOPLEFT"); ph:SetPoint("TOPRIGHT")
    BandBG(ph)
    local pi = ph:CreateTexture(nil, "ARTWORK"); pi:SetTexture(FLM_ICONS .. "ic_dungeon"); pi:SetSize(16, 16); pi:SetPoint("TOPLEFT", 8, -6)
    pp.t = Font(ph, 12.5, P.accHi); pp.t:SetPoint("LEFT", pi, "RIGHT", 6, 0); pp.t:SetPoint("RIGHT", ph, "RIGHT", -50, 0)
    pp.t:SetJustifyH("LEFT"); pp.t:SetWordWrap(false); pp.t:SetShadowColor(0, 0, 0, 1)
    pp.c = Num(ph, 13, P.tx); pp.c:SetPoint("TOPRIGHT", -8, -7)
    pp.bar = ph:CreateTexture(nil, "ARTWORK"); pp.bar:SetTexture(WHITE); pp.bar:SetHeight(4)
    pp.bar:SetPoint("TOPLEFT", 8, -26); pp.bar:SetPoint("TOPRIGHT", -8, -26); pp.bar:SetHeight(3); pp.bar:SetVertexColor(0.227, 0.169, 0.157, 1)
    pp.fill = ph:CreateTexture(nil, "ARTWORK", nil, 1); pp.fill:SetTexture(WHITE); pp.fill:SetHeight(4)
    pp.fill:SetHeight(3); pp.fill:SetPoint("TOPLEFT", pp.bar, "TOPLEFT", 0, 0); pp.fill:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
    pp.back = SmallBtn(ph, "원래 목록", 62, function() trk.prepOff = true; RefreshTracker() end); pp.back:SetPoint("BOTTOMLEFT", 8, 6)
    pp.nx = SmallBtn(ph, "건너뛰기", 56, function() local d = trk.prepData; if d and d.next then pcall(d.next) end; RefreshTracker() end); pp.nx:SetPoint("LEFT", pp.back, "RIGHT", 4, 0)
    pp.x = SmallBtn(ph, "그만", 40, function() local d = trk.prepData; if d and d.stop then pcall(d.stop) end; RefreshTracker() end); pp.x:SetPoint("LEFT", pp.nx, "RIGHT", 4, 0)
    pp.sum = Font(ph, 11, P.tx2); pp.sum:SetPoint("BOTTOMRIGHT", -8, 9); pp.sum:SetJustifyH("RIGHT")
    -- 안내 두 줄: 경로에 안 넣은 퀘 · 다른 곳에 보고할 완료 퀘 (폴스타처럼)
    pp.info = {}
    for k = 1, 2 do
        local b = CreateFrame("Button", nil, pp); b:SetHeight(16)
        b.fs = Font(b, 11, P.tx2); b.fs:SetPoint("LEFT", 6, 0); b.fs:SetPoint("RIGHT", -2, 0); b.fs:SetJustifyH("LEFT"); b.fs:SetWordWrap(false)
        b:SetScript("OnEnter", function(self)
            if not self.lines then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(self.head or "", 1, 0.82, 0)
            for _, l in ipairs(self.lines) do GameTooltip:AddLine(l, 0.9, 0.9, 0.9, true) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:Hide()
        pp.info[k] = b
    end
    pp.rows = {}
    function pp.Row(i)
        local r = pp.rows[i]
        if r then return r end
        r = CreateFrame("Frame", nil, pp); r:SetHeight(36); r:EnableMouse(true)
        r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetTexture(WHITE); r.bg:SetPoint("TOPLEFT", -4, 2); r.bg:SetPoint("BOTTOMRIGHT", 0, -2)
        r.bg:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 0.08)
        -- 금테 번호 (던전 지도 메달과 같은 느낌)
        r.rim = r:CreateTexture(nil, "BORDER"); r.rim:SetTexture(MEDIA .. "circle"); r.rim:SetSize(22, 22); r.rim:SetPoint("TOPLEFT", 0, -1)
        r.rim:SetVertexColor(0.79, 0.59, 0.24, 1)
        r.disc = r:CreateTexture(nil, "ARTWORK"); r.disc:SetTexture(MEDIA .. "circle"); r.disc:SetPoint("TOPLEFT", r.rim, 2, -2); r.disc:SetPoint("BOTTOMRIGHT", r.rim, -2, 2)
        r.disc:SetVertexColor(0.165, 0.11, 0.07, 1)
        r.nt = Num(r, 12, { 1, 0.906, 0.64 }); r.nt:SetPoint("CENTER", r.rim, "CENTER", 0, 0); r.nt:SetShadowColor(0, 0, 0, 0)
        r.title = Font(r, 13.5, P.tx); r.title:SetPoint("TOPLEFT", 28, 0); r.title:SetJustifyH("LEFT"); r.title:SetWordWrap(true)
        if r.title.SetMaxLines then r.title:SetMaxLines(2) end
        r.title:SetShadowColor(0, 0, 0, 1); r.title:SetShadowOffset(1, -1)
        r.sub = Font(r, 11.5, P.tx2); r.sub:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3); r.sub:SetJustifyH("LEFT"); r.sub:SetWordWrap(false)
        -- 가는 방법 (지금 단계만): 지하철 노선도 — 나 ● ─ 비행 4:20 ─ ● 오그리마 ─ 비행선 3:30 ─ ● 언더시티 …
        local sw = CreateFrame("Frame", nil, r); sw:SetHeight(44); sw:Hide()
        sw.base = sw:CreateTexture(nil, "BORDER"); sw.base:SetTexture(WHITE); sw.base:SetHeight(3); sw.base:SetVertexColor(0.35, 0.28, 0.27, 1)
        sw.cur = sw:CreateTexture(nil, "ARTWORK"); sw.cur:SetTexture(WHITE); sw.cur:SetHeight(3); sw.cur:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
        sw.dots, sw.names, sw.segs = {}, {}, {}
        function sw.Dot(i)
            local d = sw.dots[i]
            if d then return d end
            d = CreateFrame("Frame", nil, sw); d:SetSize(14, 14); d:EnableMouse(true)
            d.rim = d:CreateTexture(nil, "ARTWORK"); d.rim:SetTexture(MEDIA .. "circle"); d.rim:SetAllPoints()
            d.in_ = d:CreateTexture(nil, "OVERLAY"); d.in_:SetTexture(MEDIA .. "circle"); d.in_:SetPoint("TOPLEFT", 3, -3); d.in_:SetPoint("BOTTOMRIGHT", -3, 3)
            d:SetScript("OnEnter", function(self)
                if not self.tip then return end
                GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show()
            end)
            d:SetScript("OnLeave", function() GameTooltip:Hide() end)
            sw.dots[i] = d
            return d
        end
        function sw.Name(i)
            local f = sw.names[i]
            if not f then f = Font(sw, 10, P.tx2); f:SetJustifyH("CENTER"); f:SetWordWrap(false); sw.names[i] = f end
            return f
        end
        function sw.Seg(i)
            local f = sw.segs[i]
            if not f then f = Font(sw, 10, P.accHi or P.acc); f:SetJustifyH("CENTER"); f:SetWordWrap(false); sw.segs[i] = f end
            return f
        end
        r.sw = sw
        -- 할 일 줄 (A): [받기] [하기] [보고] 칩 + 퀘 이름 + 오른쪽 「연퀘 1/3」
        local al = CreateFrame("Frame", nil, r); al:Hide()
        al.lines = {}
        function al.Line(i)
            local l = al.lines[i]
            if l then return l end
            l = CreateFrame("Frame", nil, al); l:SetHeight(16)
            l.cb = l:CreateTexture(nil, "BACKGROUND"); l.cb:SetTexture(WHITE); l.cb:SetPoint("LEFT", 0, 0); l.cb:SetHeight(14)
            l.c = Font(l, 10, P.tx); l.c:SetPoint("CENTER", l.cb, "CENTER", 0, 0)
            l.tag = Font(l, 10, { 0.9, 0.71, 0.94 }); l.tag:SetPoint("RIGHT", l, "RIGHT", -2, 0); l.tag:SetJustifyH("RIGHT")
            l.t = Font(l, 11.5, P.tx); l.t:SetPoint("LEFT", l.cb, "RIGHT", 6, 0); l.t:SetPoint("RIGHT", l.tag, "LEFT", -4, 0); l.t:SetJustifyH("LEFT"); l.t:SetWordWrap(false)
            -- 「하기」 아래: 뭘 해야 하는지 (두 줄까지)
            l.o = Font(l, 10.5, P.tx2); l.o:SetJustifyH("LEFT"); l.o:SetWordWrap(true); if l.o.SetMaxLines then l.o:SetMaxLines(2) end; l.o:Hide()
            al.lines[i] = l
            return l
        end
        al.more = Font(al, 10.5, P.tx2); al.more:SetJustifyH("LEFT")
        r.al = al
        -- 입구 단계: 던전 안에서 받을 퀘 (보라 상자 · 금테 우두머리 번호 = 르엘 지도)
        local inb = CreateFrame("Frame", nil, r); inb:Hide()
        inb.bg = inb:CreateTexture(nil, "BACKGROUND"); inb.bg:SetTexture(WHITE); inb.bg:SetAllPoints(); inb.bg:SetVertexColor(0.59, 0.43, 0.86, 0.13)
        inb.bar = inb:CreateTexture(nil, "BORDER"); inb.bar:SetTexture(WHITE); inb.bar:SetWidth(2); inb.bar:SetPoint("TOPLEFT"); inb.bar:SetPoint("BOTTOMLEFT"); inb.bar:SetVertexColor(0.66, 0.54, 0.88, 0.9)
        inb.h = Font(inb, 10.5, { 0.8, 0.7, 0.96 }); inb.h:SetPoint("TOPLEFT", 8, -4)
        inb.lines = {}
        function inb.Line(i)
            local l = inb.lines[i]
            if l then return l end
            l = CreateFrame("Frame", nil, inb); l:SetHeight(16)
            l.c = l:CreateTexture(nil, "ARTWORK"); l.c:SetTexture(MEDIA .. "circle"); l.c:SetSize(14, 14); l.c:SetPoint("LEFT", 0, 0); l.c:SetVertexColor(0.165, 0.11, 0.07, 1)
            l.r = l:CreateTexture(nil, "OVERLAY"); l.r:SetTexture("Interface\\AddOns\\LeelMap\\media\\med_rim"); l.r:SetPoint("TOPLEFT", l.c, -2, 2); l.r:SetPoint("BOTTOMRIGHT", l.c, 2, -2)
            l.n = Num(l, 10, { 1, 0.906, 0.64 }); l.n:SetPoint("CENTER", l.c, "CENTER", 0, 0); l.n:SetShadowColor(0, 0, 0, 0)
            l.t = Font(l, 11.5, P.tx); l.t:SetPoint("LEFT", l.c, "RIGHT", 6, 0); l.t:SetWordWrap(false); l.t:SetJustifyH("LEFT")
            l.k = Font(l, 10, { 0.95, 0.75, 0.45 }); l.k:SetPoint("RIGHT", -4, 0)
            inb.lines[i] = l
            return l
        end
        r.inb = inb
        r.dist = Num(r, 15, { 1, 0.945, 0.957 }); r.dist:SetPoint("RIGHT", r, "TOPRIGHT", -2, -12); r.dist:SetWidth(40); r.dist:SetJustifyH("LEFT")
        r.distKo = Font(r, 13, CARROT); r.distKo:SetPoint("RIGHT", r, "TOPRIGHT", -2, -12); r.distKo:SetJustifyH("RIGHT"); r.distKo:Hide()
        r.ring = NavRing(r, 26); r.ring:SetPoint("RIGHT", r.dist, "LEFT", -5, 0)
        r:SetScript("OnEnter", function(self)
            local d, st = trk.prepData, self.st
            if not (d and st) then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText((st.where or ns.T("어디서든")) .. (st.who and (" · " .. st.who) or ""), 1, 0.82, 0)
            for _, a in ipairs(st.acts or {}) do
                local ok = d.actDone and d.actDone(a)
                GameTooltip:AddLine((ok and "|cff8fdc9b" or "|cffffffff") .. (d.actText and d.actText(a) or "") .. (ok and (" · " .. ns.T("함")) or "") .. "|r")
            end
            local pl = d.plan and d.plan[self.k]
            if pl and pl.legs then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(ns.T("가는 방법") .. (pl.t and (" · " .. ns.T("약") .. " " .. d.clock(pl.t)) or ""), 1, 0.6, 0.24)
                for _, l in ipairs(pl.legs) do GameTooltip:AddLine("  " .. l, 0.85, 0.85, 0.85, true) end
            end
            GameTooltip:AddLine(" ")
            ns.T.Add(GameTooltip, "르엘 던전 퀘스트 탭에서 짠 길 · 퀘 자료: Questie", 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pp.rows[i] = r
        return r
    end
    pp:Hide()
    trk.prep = pp
    -- [원래 목록]일 때 위에 남는 작은 띠
    local pm = CreateFrame("Frame", nil, trk); pm:SetHeight(24)
    BandBG(pm)
    local pmi = pm:CreateTexture(nil, "ARTWORK"); pmi:SetTexture(FLM_ICONS .. "ic_dungeon"); pmi:SetSize(16, 16); pmi:SetPoint("LEFT", 8, 0)
    pm.t = Font(pm, 12, P.accHi); pm.t:SetPoint("LEFT", pmi, "RIGHT", 6, 0); pm.t:SetPoint("RIGHT", -52, 0)
    pm.t:SetJustifyH("LEFT"); pm.t:SetWordWrap(false)
    pm.b = SmallBtn(pm, "보기", 44, function() trk.prepOff = nil; RefreshTracker() end); pm.b:SetPoint("RIGHT", -4, 0)
    pm:Hide()
    trk.prepMini = pm
    -- 근처 반납을 알아서 길 앞으로 (C안): 싸우는 중이 아니고, 아직 앞에 없을 때만
    function trk.AutoFront(g)
        if not g or InCombatLockdown() or UnitAffectingCombat("player") then return end
        trk.nearHold = trk.nearHold or {}
        if trk.nearHold[g.npc] then return end
        local route = Route()
        local first = route[1]
        if first and first.done and TurnNpc(first) == g.npc then return end   -- 이미 맨 앞
        local before = {}
        for i, id in ipairs(CDB.route) do before[i] = id end
        local beforeTotal = CDB.total
        trk.PullNear()
        Toast("근처 반납 " .. #g.list .. "개를 앞으로 옮겼어요", g.npc, "되돌리기", function()
            CDB.route = before
            CDB.total = beforeTotal
            trk.nearHold[g.npc] = true
            RefreshTracker(); RefreshBoard()
        end, "근처 반납 " .. #g.list .. "개를 앞으로", g.npc)
        if trk.band and trk.band:IsShown() then trk.band.left = 5 end
    end
    function trk.PullNear()
        local g = trk.nearG or NearTurnins()
        if not g then return end
        CDB.route = CDB.route or {}
        local front, keep = {}, {}
        for _, e in ipairs(g.list) do Sel()[e.id] = true; front[#front + 1] = e.id end
        local inFront = {}
        for _, id in ipairs(front) do inFront[id] = true end
        for _, id in ipairs(CDB.route) do if not inFront[id] then keep[#keep + 1] = id end end
        for _, id in ipairs(keep) do front[#front + 1] = id end
        CDB.total = math.max(CDB.total or 0, #front)
        CDB.route = front
        RefreshTracker(); RefreshBoard()
    end

    trk.more = Font(trk, 11, DIM); trk.more:SetJustifyH("LEFT"); trk.more:SetShadowColor(0, 0, 0, 1)
    trk.hint = Font(trk, 12, P.tx); trk.hint:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -10); trk.hint:SetPoint("RIGHT", 0, 0)
    trk.hint:SetJustifyH("LEFT"); trk.hint:SetSpacing(3); trk.hint:SetShadowColor(0, 0, 0, 1)
    trk.pick = Button(trk, "할 퀘 고르기", true, ToggleBoard, 110)


    local tp = DB.trkPos
    if tp then local k = trk:GetScale() or 1; trk:SetPoint(tp[1], UIParent, tp[2], tp[3] / k, tp[4] / k) else trk:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -280) end
    -- 예전 방식(가운데 기준)으로 저장된 자리는 처음 한 번 왼쪽 위 기준으로 바꿔요
    if not tp or tp[1] ~= "TOPLEFT" then C_Timer.After(0.5, function() if trk:GetLeft() then trk.SavePos() end end) end

    -- 크기 손잡이 (오른쪽 아래): 끌면 폭 · 최대 길이 조절, 오른쪽 클릭 = 처음 크기
    local grip = CreateFrame("Button", nil, trk)
    grip:SetSize(18, 18)
    grip:SetFrameLevel(trk:GetFrameLevel() + 10)
    local gt = grip:CreateTexture(nil, "OVERLAY"); gt:SetTexture(MEDIA .. "grip_resize"); gt:SetAllPoints()
    grip:SetAlpha(0.55)
    grip:RegisterForClicks("RightButtonUp")
    -- 끄는 동안 최대 크기 테두리
    local box = CreateFrame("Frame", nil, trk)
    box:SetPoint("TOPLEFT", -6, 6)
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local e = box:CreateTexture(nil, "OVERLAY"); e:SetTexture(WHITE)
        e:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 0.7)
        if side == "TOP" or side == "BOTTOM" then e:SetPoint(side .. "LEFT"); e:SetPoint(side .. "RIGHT"); e:SetHeight(1.5)
        else e:SetPoint("TOP" .. side); e:SetPoint("BOTTOM" .. side); e:SetWidth(1.5) end
    end
    box:Hide()
    trk.grip, trk.box = grip, box
    grip:SetScript("OnEnter", function(self)
        self:SetAlpha(1)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); ns.T.Set(GameTooltip, "끌면 크기 조절")
        ns.T.Add(GameTooltip, "옆으로 = 폭 · 아래로 = 최대 길이", 0.8, 0.8, 0.8)
        ns.T.Add(GameTooltip, "오른쪽 클릭: 처음 크기", 0.75, 0.75, 0.75); GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function(self) if not self.drag then self:SetAlpha(0.55) end; GameTooltip:Hide() end)
    grip:SetScript("OnClick", function() DB.trkW, DB.trkH = nil, nil; trk:SetWidth(290); RefreshTracker() end)
    grip:SetScript("OnMouseDown", function(self, b)
        if b ~= "LeftButton" then return end
        local s = UIParent:GetEffectiveScale()
        local cx, cy = GetCursorPosition()
        self.drag = { x = cx / s, y = cy / s, w = trk:GetWidth(), h = DB.trkH or math.max(trk:GetHeight(), 120) }
        box:Show()
        self:SetScript("OnUpdate", function()
            local nx, ny = GetCursorPosition()
            nx, ny = nx / s, ny / s
            local w = math.max(200, math.min(560, self.drag.w + (nx - self.drag.x)))
            local h = math.max(90, math.min(1000, self.drag.h + (self.drag.y - ny)))
            DB.trkW, DB.trkH = math.floor(w + 0.5), math.floor(h + 0.5)
            trk:SetWidth(DB.trkW)
            box:SetSize(DB.trkW + 12, DB.trkH + 12)
            RefreshTracker()
        end)
        box:SetSize(trk:GetWidth() + 12, self.drag.h + 12)
    end)
    grip:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil); self.drag = nil; box:Hide(); self:SetAlpha(0.55)
    end)

    -- 지금 할 퀘(첫 줄)의 방향 · 거리
    local acc = 0
    local nearAcc = 0
    trk:SetScript("OnUpdate", function(self, el)
        acc = acc + el
        nearAcc = nearAcc + el
        if nearAcc > 1 then
            nearAcc = 0
            local g = NearTurnins()
            local sig = g and (g.npc .. #g.list) or ""
            -- 되돌리기 한 NPC는 멀어지면(150m 밖) 다시 옮길 수 있게
            for npc in pairs(self.nearHold or {}) do
                if not (g and g.npc == npc) then self.nearHold[npc] = nil end
            end
            if sig ~= (self.nearSig or "") then
                self.nearSig = sig
                if g then
                    if DB.autoNear ~= false and CDB.route and #CDB.route > 0 then
                        self.AutoFront(g)
                    else
                        NearToast(g)
                    end
                end
                RefreshTracker()
            elseif g and self.near:IsShown() then
                self.near.d:SetText(g.d < 15 and "" or ("%dm"):format(g.d))
            end
        end
        if acc < 0.1 then return end
        acc = 0
        if self.prep and self.prep:IsShown() then
            local r = self.prep.rows[1]
            local st = r and r:IsShown() and r.cur and r.st
            local tg = self.prepData and self.prepData.target
            if not (st and tg) then r.ring.carrot:Hide(); r.ring:SetProgress(0); r.dist:SetText(""); return end
            local m = PlayerMap()
            local px, py = PlayerXY(m)
            local pc, pv
            if px and C_Map.GetWorldPosFromMapPos and CreateVector2D then
                local okW, c0, v0 = pcall(C_Map.GetWorldPosFromMapPos, m, CreateVector2D(px / 100, py / 100))
                if okW then pc, pv = c0, v0 end
            end
            if not pv or pc ~= tg.c then
                -- 다른 대륙 (언더시티 ↔ 칼림도어 등): 방향 대신 「다른 대륙」
                r.ring.carrot:Hide(); r.ring:SetProgress(0); r.dist:SetText("")
                if pv and pc ~= tg.c then r.distKo:SetText(ns.T("다른 대륙")); r.distKo:Show(); r.ring:Hide() else r.distKo:Hide() end
                return
            end
            r.ring:Show()
            local dx, dy = tg.x - pv.x, tg.y - pv.y
            local yd = math.sqrt(dx * dx + dy * dy)
            local ang = math.atan2(dy, dx)
            local f = GetPlayerFacing and GetPlayerFacing()
            if f and not (issecretvalue and issecretvalue(f)) then
                local want = ang - f
                local cur = self.prepAng or want
                local dd = (want - cur + math.pi) % (2 * math.pi) - math.pi
                if math.abs(dd) >= 0.03 then cur = cur + dd * 0.35 end
                self.prepAng = cur
                r.ring.carrot:SetRotation(cur); r.ring.carrot:Show()
            else r.ring.carrot:Hide() end
            -- 조각이 바뀌면 (비행 조련사 도착 → 다음) 링을 다시 처음부터
            local tk = ("%d:%d"):format(tg.x, tg.y)
            if self.prepTk ~= tk then self.prepTk = tk; self.prepMax = yd; RefreshTracker() end
            -- 노선도 첫 구간이 걷기면 거리도 실시간 · 띠 전체 시간은 5초마다 다시
            local sw = r.sw
            local pl = self.prepData and self.prepData.plan and self.prepData.plan[r.k]
            if sw and sw:IsShown() and sw.segs[1] and pl and pl.segs and pl.segs[1] and pl.segs[1].kind == "walk" then
                sw.segs[1]:SetText(yd >= 1000 and ("%.1fkm"):format(yd / 1000) or ("%dm"):format(yd))
            end
            self.prepRef = (self.prepRef or 0) + 0.1
            if self.prepRef > 5 then self.prepRef = 0; RefreshTracker() end
            if yd then
                if yd > (self.prepMax or 0) then self.prepMax = yd end
                local p = (yd < 15) and 1 or (1 - yd / math.max(self.prepMax, 1))
                r.ring:SetProgress(math.floor(p * 40 + 0.5) / 40)
                if yd < 15 then r.dist:SetText(""); r.distKo:SetText(ns.T("여기")); r.distKo:Show()
                else r.distKo:Hide(); r.dist:SetText(yd >= 1000 and ("%.1fk"):format(yd / 1000) or ("%dm"):format(yd)) end
            end
            return
        end
        local r = self.rows[1]
        local e = r and r:IsShown() and r.cur and r.e
        if not e then return end
        local m = PlayerMap()
        local px, py = PlayerXY(m)
        local x, y = QuestPos(e, m)
        if not (px and x) then r.arrow:Hide(); r.ring:SetProgress(0); r.dist:SetText("") return end
        local yd, dx, dy = Yards(m, px, py, x, y)
        local ang = yd and math.atan2(dy, dx) or math.atan2(-(x - px) * 1.5, -(y - py))
        local f = GetPlayerFacing and GetPlayerFacing()
        if f then
            -- 당근 방향은 부드럽게 따라가요 (걸을 때 위치 값이 조금씩 튀어도 안 떨리게)
            local want = ang - f
            local cur = self.navAng or want
            local d = (want - cur + math.pi) % (2 * math.pi) - math.pi
            if math.abs(d) < 0.03 then cur = cur else cur = cur + d * 0.35 end
            self.navAng = cur
            r.arrow:SetRotation(cur); r.arrow:Show()
        else r.arrow:Hide() end
        -- 링: 이 퀘를 따라가기 시작했을 때(가장 멀었을 때) 거리 대비 얼마나 왔나
        if yd then
            if self.navId ~= e.id then self.navId = e.id; self.navMax = yd end
            if yd > (self.navMax or 0) then self.navMax = yd end
            local p = (yd < 15) and 1 or (1 - yd / math.max(self.navMax, 1))
            p = math.floor(p * 40 + 0.5) / 40      -- 2.5% 단위로만 움직여서 링 끝이 덜 떨리게
            r.ring:SetProgress(p)
            if yd < 15 then
                r.dist:SetText(""); r.distKo:SetText("여기"); r.distKo:Show()
            else
                r.distKo:Hide()
                r.dist:SetText(yd >= 1000 and ("%.1fk"):format(yd / 1000) or ("%dm"):format(yd)); r.dist:SetTextColor(1, 0.945, 0.957)
            end
        else
            r.ring:SetProgress(0); r.dist:SetText(""); r.distKo:Hide()
        end
    end)
    trk:Hide()
end

-- 근처(약 150m)에서 반납할 수 있는 완료 퀘: 가장 가까운 NPC 하나 기준으로 묶어요
local NEAR_YD = 150
NearTurnins = function()
    if DB and DB.nearTurnin == false then return end
    local m = PlayerMap()
    local px, py = PlayerXY(m)
    if not px then return end
    local groups = {}
    for _, e in ipairs(log) do
        if e.done and e.id then
            local x, y, src = QuestPos(e, m)
            if x and src ~= "none" then
                local yd = Yards(m, px, py, x, y)
                local d = yd or (math.sqrt((x - px) ^ 2 + (y - py) ^ 2) * 15)
                if d <= NEAR_YD then
                    local t = TurnInInfo(e)
                    local npc = NpcKo((t and t.npc) or (guide[e.key] and guide[e.key].npc)) or "반납 NPC"
                    local g = groups[npc]
                    if not g then g = { npc = npc, list = {}, d = d, x = x, y = y }; groups[npc] = g end
                    g.list[#g.list + 1] = e
                    if d < g.d then g.d = d end
                end
            end
        end
    end
    local best
    for _, g in pairs(groups) do if not best or g.d < best.d then best = g end end
    return best
end

local seenNear = {}
NearToast = function(g)
    if not g or seenNear[g.npc] then return end
    seenNear[g.npc] = true
    local t0 = _G.ForgLevelingFrame
    if t0 and t0:IsShown() and not DB.trkFold then return end   -- 추적 창의 노란 반납 띠가 이미 알려 줘요
    if Toast then Toast("근처에서 반납할 수 있어요", ns.T("%s · %d개"):format(g.npc, #g.list), "길 앞으로", function()
        if trk and trk.PullNear then trk.PullNear() end
    end) end
end

----------------------------------------------------------------------
-- 목표 달성 (D안): 목표가 다 차는 순간 판 머리 초록 알약 + 그 퀘 줄 반짝 + 르엘 소리
----------------------------------------------------------------------
local goal                -- { id, t, full }
local stampFx             -- 도장 효과 중인 퀘 { id, big }
local newAt = {}          -- 새로 길에 넣은 퀘 id → 넣은 시각 ("새 퀘" 꼬리표 1분)
local GOAL_SEC = 8
-- 소리: 목표 하나 참 → 짧은 "또롱"(goal1) / 퀘스트 완료 → 깡총깡총깡총 + 오르골(done)
--   DB.sndOff = true 면 둘 다 꺼요
local SND_DIR = "Interface\\AddOns\\ForgLeveling\\media\\"
local sndHandle
local function PlayOgg(name)
    if sndHandle and StopSound then pcall(StopSound, sndHandle, 200) end
    local ok, will, h = pcall(PlaySoundFile, SND_DIR .. name .. ".ogg", "Master")
    sndHandle = ok and will and h or nil
end
local function DoneSound() PlayOgg("done") end
-- 물어볼 때 (새 퀘 넣을까요? · 근처 반납 들를까요?): 깡총 + "띠링?"
local function AskSound() if not DB.sndOff then PlayOgg("ask") end end
local function Voice(kind)
    if DB.sndOff then return end
    if kind == "zone" then return end
    if kind == "goal" then PlayOgg("goal1") else DoneSound() end
end
-- 퀘스트 완료: 토끼 도장 쾅 (A안)
--   0~0.15초 크게(140%) → 제 크기로 튕기며 찍힘 + 고리 두 개 퍼짐, 0.9초까지 머문 뒤 작아지며 이름 옆 작은 도장으로
--   싸우는 중이면 절반 크기
local function StampFx(id)
    if not trk or DB.fxOff then return end
    local row
    for _, r in ipairs(trk.rows or {}) do if r:IsShown() and r.e and r.e.id == id then row = r break end end
    if not row then return end
    local fx = trk.stampFx
    if not fx then
        fx = CreateFrame("Frame", nil, trk)
        fx:SetFrameStrata(trk:GetFrameStrata()); fx:SetFrameLevel(trk:GetFrameLevel() + 30)
        fx:SetSize(80, 80)
        fx.r1 = fx:CreateTexture(nil, "ARTWORK", nil, 1); fx.r1:SetTexture(FLM .. "stamp_ring")
        fx.r2 = fx:CreateTexture(nil, "ARTWORK", nil, 1); fx.r2:SetTexture(FLM .. "stamp_ring")
        fx.big = fx:CreateTexture(nil, "OVERLAY", nil, 3); fx.big:SetTexture(FLM .. "stamp")
        for _, t in ipairs({ fx.r1, fx.r2, fx.big }) do t:SetPoint("CENTER") end
        fx.r1:SetVertexColor(P.acc[1], P.acc[2], P.acc[3]); fx.r2:SetVertexColor(P.acc[1], P.acc[2], P.acc[3])
        pcall(fx.big.SetRotation, fx.big, -0.21)
        trk.stampFx = fx
    end
    local k = (InCombatLockdown() or UnitAffectingCombat("player")) and 0.5 or 1
    local size = 78 * k
    fx:ClearAllPoints(); fx:SetPoint("CENTER", row, "TOPLEFT", math.min(trk:GetWidth() * 0.62, 220), -24)
    stampFx = { id = id, big = true }
    fx.t = 0
    fx:Show()
    fx:SetScript("OnUpdate", function(self, el)
        self.t = self.t + el
        local t = self.t
        -- 도장: 0.15초 동안 140% → 100% (살짝 튕김)
        local s
        if t < 0.15 then
            local u = t / 0.15
            s = 1.4 - 0.48 * u * u            -- 92% 까지 눌렸다가
        elseif t < 0.25 then
            s = 0.92 + 0.08 * ((t - 0.15) / 0.1)
        elseif t < 0.9 then
            s = 1
        else
            s = math.max(0.26, 1 - (t - 0.9) / 0.25 * 0.74)   -- 작아지며 사라짐 (이름 옆 작은 도장으로)
        end
        local a = (t < 0.06 and t / 0.06) or (t > 1.0 and math.max(0, 1 - (t - 1.0) / 0.15)) or 1
        self.big:SetSize(size * s, size * s); self.big:SetAlpha(a)
        -- 고리 두 개: 찍히는 순간부터 퍼지며 흐려짐
        local function Ring(tex, delay)
            local u = (t - 0.12 - delay) / 0.45
            if u < 0 or u > 1 then tex:Hide() return end
            local rs = size * (1.05 + 0.75 * u)
            tex:SetSize(rs, rs); tex:SetAlpha(0.7 * (1 - u)); tex:Show()
        end
        Ring(self.r1, 0); Ring(self.r2, 0.1)
        if t > 1.15 then
            self:Hide(); self:SetScript("OnUpdate", nil)
            stampFx = nil
            if RefreshTracker then RefreshTracker() end
        end
    end)
end

local function GoalLive(e)
    return goal and e and goal.id == e.id and (GetTime() - goal.t) < GOAL_SEC
end
local function Goal(id, full, sub)
    goal = { id = id, t = GetTime(), full = full }
    if full then
        -- "퀘스트를 완료했습니다." + 길에 할 퀘가 남았으면 "다음 퀘스트로", 없으면 "반납하러"
        local more = false
        for _, e in ipairs(Route()) do
            if not e.done and e.id ~= id then more = true; break end
        end
        Voice(more and "next" or "done")
    else
        Voice("goal")      -- 목표 하나만 찬 건 짧은 효과음
    end
    if trk and trk.goal and not DB.trkFold then
        local g = trk.goal
        g:Style(full)
        g.fs:SetText(full and "퀘스트 완료!" or "목표 달성!")
        g.sub:SetText(full and "반납하러 가요" or (sub or ""))
        g.dur = 3; g.left = 3
        g:SetAlpha(0)
        g:Show()
        if RefreshTracker then RefreshTracker() end
    end
    C_Timer.After(GOAL_SEC + 0.1, function() if RefreshTracker then RefreshTracker() end end)
    if full then
        -- 줄이 반납 모양으로 다시 그려진 다음에 찍어요
        C_Timer.After(0.05, function()
            if RefreshTracker then RefreshTracker() end
            StampFx(id)
        end)
    end
end
local prevObj = {}
local function CheckGoals()
    local hitId, hitFull, hitSub
    local seen = {}
    for _, e in ipairs(log) do
        if e.id then
            seen[e.id] = true
            local cur = { done = e.done }
            for j, o in ipairs(e.objs) do cur[j] = o.done end
            local p = prevObj[e.id]
            if p then
                if e.done and p.done == false then hitId, hitFull = e.id, true
                elseif not hitId then
                    for j = 1, #e.objs do
                        if cur[j] and p[j] == false then
                            hitId = e.id
                            local o = e.objs[j]
                            hitSub = o and ((o.have and o.need) and ("%s %d/%d"):format(o.text, o.have, o.need) or o.text) or nil
                            break
                        end
                    end
                end
            end
            prevObj[e.id] = cur
        end
    end
    for id in pairs(prevObj) do if not seen[id] then prevObj[id] = nil end end
    if hitId then Goal(hitId, hitFull, hitSub) end
end

----------------------------------------------------------------------
-- 지도: 고른 퀘만 (2안) · Leel Quest에서 고른 퀘(+ 반납할 퀘)만 Questie 지도 목표를 보여요
--   Questie의 "추적 안 하는 퀘 아이콘 숨기기"를 빌려 써요: 켤 때 원래 값을 기억했다가 끄면 돌려놔요
--   아무것도 안 골랐으면 거르지 않아요 (지도가 텅 비지 않게) · 받을 수 있는 ! 는 늘 그대로
--   지도 왼쪽 아래 스위치 [고른 퀘만 | 전부]
----------------------------------------------------------------------
do
local QSync = {}
ns.QSync = QSync
function QSync.Mod(n)
    local QL = _G.QuestieLoader
    if not (QL and QL.ImportModule) then return end
    local ok, m = pcall(QL.ImportModule, QL, n)
    if ok then return m end
end
function QSync.SelOnly() return DB and DB.mapSelOnly ~= false end
-- 거르기는 "할 일"(아직 안 끝난 퀘)을 하나라도 골랐을 때만 · 반납할 퀘만 골라 둔 상태면 목표를 다 보여요
function QSync.Active()
    if not CDB then return false end
    for id in pairs(Sel()) do
        local done = false
        if C_QuestLog and C_QuestLog.IsComplete then local ok, r = pcall(C_QuestLog.IsComplete, id); done = ok and r and true or false end
        if not done then return true end
    end
    return false
end
function QSync.Show(qid)
    if Sel()[qid] then return true end
    if C_QuestLog and C_QuestLog.IsComplete then
        local ok, r = pcall(C_QuestLog.IsComplete, qid); if ok and r then return true end   -- 반납할 퀘는 늘
    end
    return false
end
-- 2판: Questie 설정은 건드리지 않고, 이미 그려진 목표 아이콘(몬스터 · 물건 · 아이템 · 이벤트)만 직접 숨겼다 보였다 해요
--   (1판은 Questie "추적 안 하는 퀘 숨기기"를 빌렸는데, 숨긴 동안 아이콘을 안 만들어서 다시 켤 때 안 돌아왔어요)
--   반납 ? · 받을 ! 는 늘 그대로 · Questie가 다시 보이게 해도 잠깐 뒤에 또 맞춰요
local OBJ = { monster = true, object = true, item = true, event = true }
function QSync.Paint()
    local QM = QSync.Mod("QuestieMap")
    local frames = QM and QM.questIdFrames
    if not frames then return end
    local filt = QSync.SelOnly() and QSync.Active()
    for qid, list in pairs(frames) do
        local hide = filt and not QSync.Show(qid)
        for _, fn in pairs(list) do
            local f = _G[fn]
            local d = f and f.data
            if d and OBJ[d.Type] and f.FakeHide then
                if hide then
                    if not f.hidden then pcall(f.FakeHide, f); f.leelHid = true end
                elseif f.leelHid then
                    f.leelHid = nil
                    local okH, should = pcall(f.ShouldBeHidden, f)
                    if not (okH and should) then pcall(f.FakeShow, f) end
                end
            end
        end
    end
end
function QSync.Apply(force)
    local Q = _G.Questie
    if not (Q and Q.db and Q.db.profile) then return end
    -- 1판이 바꿔 둔 Questie 설정은 원래대로 + 아이콘을 한 번 다시 깔아요 (그동안 안 만들어진 것)
    if DB and DB.qPrevHide ~= nil then
        Q.db.profile.hideUntrackedQuestsMapIcons = DB.qPrevHide; DB.qPrevHide = nil
        local QQ, TL = QSync.Mod("QuestieQuest"), QSync.Mod("ThreadLib")
        if QQ and QQ.GetAllQuestIds and TL and TL.ThreadInstant and not InCombatLockdown() then
            pcall(TL.ThreadInstant, function()
                QQ:GetAllQuestIds()
                local MIV = QSync.Mod("MapIconVisibility")
                if MIV and MIV.Refresh then MIV.Refresh() elseif QQ.ShowQuestIcons then QQ:ShowQuestIcons() end
                C_Timer.After(0.5, function() pcall(QSync.Paint) end)
            end)
        end
    end
    pcall(QSync.Paint)
    if QSync.chip then QSync.chip.Paint() end
    -- Questie가 나중에 다시 보이게 하는 경우(지도 열기 · 퀘 갱신)를 위해 지도가 열린 동안 가끔 다시
    if not QSync.ticker then
        QSync.ticker = C_Timer.NewTicker(1.5, function()
            if (WorldMapFrame and WorldMapFrame:IsShown()) or (Minimap and Minimap:IsVisible()) then pcall(QSync.Paint) end
        end)
    end
end

-- 지도 왼쪽 위 알약 (2안): [토끼 고른 퀘만 (분홍 스위치)] · 지역 레벨 알약과 같은 모양 · 누르면 켬/끔
function QSync.Chip()
    if QSync.chip or not _G.QuestieLoader then return end
    local wm = WorldMapFrame
    local sc = wm and wm.ScrollContainer
    if not sc then return end
    local c = CreateFrame("Button", nil, wm)
    c:SetFrameStrata(sc:GetFrameStrata() or "HIGH")
    c:SetFrameLevel(math.min(sc:GetFrameLevel() + 9950, 9990))
    c:SetHeight(26); c:SetPoint("TOPLEFT", sc, "TOPLEFT", 10, -10)
    wm.leelQuestOnly = c   -- Leel Map 던전 경로 지도가 뜨면 잠깐 숨겨요
    -- 왼쪽 위에 지도 단추(!)가 있으면 그 오른쪽 · 없으면 왼쪽 끝
    function c.Place()
        local sl, st = sc:GetLeft(), sc:GetTop()
        local x = 10
        if sl and st then
            local list = {}
            for _, f in ipairs(wm.overlayFrames or {}) do list[#list + 1] = f end
            for _, f in ipairs({ sc:GetChildren() }) do list[#list + 1] = f end
            for _, f in ipairs(list) do
                if f ~= c and f.IsShown and f:IsShown() and f.GetLeft then
                    local ok, l, t, w, h = pcall(function() return f:GetLeft(), f:GetTop(), f:GetWidth(), f:GetHeight() end)
                    if ok and l and t and w and w >= 16 and w <= 48 and h >= 16 and h <= 48
                        and l - sl > -6 and l - sl < 30 and st - t > -6 and st - t < 40 then
                        x = math.max(x, math.floor(l - sl + w + 6))
                    end
                end
            end
        end
        c:ClearAllPoints(); c:SetPoint("TOPLEFT", sc, "TOPLEFT", x, -10)
    end
    Plate(c, 13, { 0.165, 0.118, 0.11, 0.96 }, { P.acc[1], P.acc[2], P.acc[3], 0.7 })
    local ic = c:CreateTexture(nil, "ARTWORK"); ic:SetSize(18, 18); ic:SetPoint("LEFT", 6, 0)
    ic:SetTexture(MEDIA .. "bunny")
    local fs = Font(c, 12.5, P.tx); fs:SetPoint("LEFT", ic, "RIGHT", 4, 0); fs:SetText(ns.T("고른 퀘만"))
    -- 스위치 (Leel Quest "자동"과 같은 분홍)
    local sw = CreateFrame("Frame", nil, c); sw:SetSize(30, 16); sw:SetPoint("LEFT", fs, "RIGHT", 7, 0)
    sw.track = RR(sw, 8, P.acc, "ARTWORK", 0, 0)
    sw.knob = sw:CreateTexture(nil, "OVERLAY"); sw.knob:SetTexture(MEDIA .. "circle"); sw.knob:SetSize(12, 12)
    c:SetWidth(6 + 18 + 4 + fs:GetStringWidth() + 7 + 30 + 7)
    c:SetScript("OnClick", function()
        DB.mapSelOnly = not QSync.SelOnly(); QSync.Apply(true)
    end)
    c:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        local on = QSync.SelOnly()
        GameTooltip:AddLine(ns.T(on and "지도: 고른 퀘만" or "지도: 전부"), P.acc[1], P.acc[2], P.acc[3])
        GameTooltip:AddLine(ns.T(on and "Leel Quest에서 고른 퀘 · 반납할 퀘만 지도에 목표가 보여요" or "Questie 목표를 전부 보여요"), 1, 1, 1, true)
        GameTooltip:AddLine(ns.T("아무것도 안 골랐으면 전부 보여요 · 받을 퀘 ! 는 늘 보여요"), DIM[1], DIM[2], DIM[3], true)
        GameTooltip:AddLine(ns.T(on and "누르면 전부 보기" or "누르면 고른 퀘만"), DIM[1], DIM[2], DIM[3])
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    function c.Paint()
        local on = QSync.SelOnly()
        sw.track:SetColor(on and { 1, 0.56, 0.67 } or { 0.35, 0.27, 0.28 })
        sw.knob:ClearAllPoints(); sw.knob:SetPoint("CENTER", sw, on and "RIGHT" or "LEFT", on and -8 or 8, 0)
        sw.knob:SetVertexColor(1, 1, 1, 1)
        ic:SetDesaturated(not on); ic:SetAlpha(on and 1 or 0.6)
        if on then fs:SetTextColor(P.tx[1], P.tx[2], P.tx[3]) else fs:SetTextColor(DIM[1], DIM[2], DIM[3]) end
        -- 던전 경로 지도가 떠 있으면 비켜요 (그 위 진행 알약과 겹치지 않게)
        local dv = _G.LeelMap_DungeonView
        c:SetShown(not (dv and dv:IsShown()))
        pcall(c.Place)
    end
    c.Paint()
    local dv = _G.LeelMap_DungeonView
    if dv then dv:HookScript("OnShow", function() c:Hide() end); dv:HookScript("OnHide", function() c:Show() end) end
    if wm.OnMapChanged then hooksecurefunc(wm, "OnMapChanged", function() C_Timer.After(0.1, function() pcall(c.Place) end) end) end
    QSync.chip = c
end
do
    local qev = CreateFrame("Frame")
    qev:RegisterEvent("PLAYER_ENTERING_WORLD"); qev:RegisterEvent("PLAYER_REGEN_ENABLED"); qev:RegisterEvent("QUEST_LOG_UPDATE")
    qev:SetScript("OnEvent", function(_, e)
        if not DB then return end
        if e == "PLAYER_ENTERING_WORLD" then
            C_Timer.After(4, function() pcall(QSync.Apply, true); pcall(QSync.Chip) end)
        elseif e == "PLAYER_REGEN_ENABLED" and QSync.pending then
            QSync.pending = false; pcall(QSync.Apply, true)
        elseif e == "QUEST_LOG_UPDATE" and QSync.SelOnly() and not QSync.qlSoon then
            -- 퀘가 완료되면 반납 아이콘이 보이게 (고르지 않았어도)
            QSync.qlSoon = true
            C_Timer.After(1, function() QSync.qlSoon = false; pcall(QSync.Apply) end)
        end
    end)
    if WorldMapFrame then WorldMapFrame:HookScript("OnShow", function() pcall(QSync.Chip); if QSync.chip then QSync.chip.Paint(); C_Timer.After(0.2, function() pcall(QSync.chip.Place) end) end end) end
end
-- 점검: /르엘퀘지도  (고른 퀘 · 반납 · Questie 아이콘 수 · 숨김 수)
SLASH_LEELQMAP1 = "/르엘퀘지도"; SLASH_LEELQMAP2 = "/leelqmap"
SlashCmdList.LEELQMAP = function()
    local P = function(m) print("|cfff2b3c2[르엘 퀘 지도]|r " .. m) end
    local Q, QQ, QM = _G.Questie, QSync.Mod("QuestieQuest"), QSync.Mod("QuestieMap")
    P(("고른 퀘만=%s · 거르는 중=%s · Questie=%s · 숨기기 설정=%s · 원래값=%s"):format(tostring(QSync.SelOnly()), tostring(QSync.Active()),
        tostring(Q ~= nil), tostring(Q and Q.db and Q.db.profile and Q.db.profile.hideUntrackedQuestsMapIcons), tostring(DB and DB.qPrevHide)))
    for id in pairs(Sel()) do
        local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id) or "?"
        local okC, done = pcall(C_QuestLog.IsComplete, id)
        local show = not (QSync.SelOnly() and QSync.Active()) or QSync.Show(id)
        local n, hid, mine, sbh, objs = 0, 0, 0, 0, 0
        local list = QM and QM.questIdFrames and QM.questIdFrames[id]
        if list then for _, fn in pairs(list) do
            n = n + 1; local f = _G[fn]
            if f then
                if f.hidden then hid = hid + 1 end
                if f.leelHid then mine = mine + 1 end
                if f.data and OBJ[f.data.Type] then objs = objs + 1 end
                local okH, r = pcall(f.ShouldBeHidden, f); if okH and r then sbh = sbh + 1 end
            end
        end end
        P(("%d %s · 완료=%s · 보여야=%s · 아이콘 %d개 (목표 %d · 숨김 %d · 르엘이 숨김 %d · Questie가 숨기려 함 %d)"):format(id, tostring(title), tostring(okC and done), tostring(show), n, objs, hid, mine, sbh))
    end
    -- 지금 지도 지역의 퀘 (고르지 않은 것 포함) 몇 개
    local cnt, mineAll = 0, 0
    for qid, list in pairs((QM and QM.questIdFrames) or {}) do cnt = cnt + 1; for _, fn in pairs(list) do local f = _G[fn]; if f and f.leelHid then mineAll = mineAll + 1 end end end
    P(("Questie 퀘 %d개 · 르엘이 숨긴 아이콘 전체 %d개"):format(cnt, mineAll))
end
end   -- QSync

RefreshTracker = function()
    pcall(ns.QSync.Apply)   -- 고른 퀘가 바뀌면 지도도 (바뀐 게 없으면 바로 끝)
    if not trk then return end
    if trk.autoBtn then pcall(trk.autoBtn.Paint) end   -- 허브에서 바꿔도 알약이 따라가요
    -- 반납 상자가 다 비면(그 NPC 반납을 다 했으면) "반납 끝!" 띠 2초
    do
        local nowNpc = {}
        for _, id in ipairs(CDB.route or {}) do
            local e = byId[id]
            local npc = e and Sel()[id] and TurnNpc(e)
            if npc then nowNpc[npc] = nowNpc[npc] or {}; table.insert(nowNpc[npc], id) end
        end
        for npc, ids in pairs(trk.lastNpcs or {}) do
            if not nowNpc[npc] then
                local gone = true
                for _, id in ipairs(ids) do if byId[id] then gone = false end end
                if gone and trk.goal and not DB.trkFold then
                    local g = trk.goal
                    g:Style(true); g.fs:SetText("반납 끝!"); g.sub:SetText(npc)
                    g.dur = 2; g.left = 2; g:SetAlpha(0); g:Show()
                end
            end
        end
        trk.lastNpcs = nowNpc
    end
    -- 근처 반납 노란 띠
    local near = NearTurnins()
    trk.nearG = near
    -- 근처 반납이 새로 생기면 한 번 "띠링?" (같은 NPC면 다시 안 울려요)
    if near and near.npc ~= trk.nearSnd then trk.nearSnd = near.npc; if AskSound then AskSound() end
    elseif not near then trk.nearSnd = nil end
    if near and not DB.trkFold and DB.autoNear == false then
        trk.near.t:SetText(ns.T("여기서 반납 %d개 · %s"):format(#near.list, near.npc))
        trk.near.d:SetText(near.d < 15 and "" or ("%dm"):format(near.d))
        trk.near:Show()
    else
        trk.near:Hide()
    end
    local bandH = trk.band:IsShown() and 32 or 0
    trk.near:ClearAllPoints()
    trk.near:SetPoint("TOPLEFT", trk.head, "BOTTOMLEFT", 0, -6 - bandH); trk.near:SetPoint("TOPRIGHT", trk.head, "BOTTOMRIGHT", 0, -6 - bandH)
    local nearH = (trk.near:IsShown() and 30 or 0) + bandH
    -- 목표 달성 · 완료 띠: 위의 띠들 바로 아래
    if trk.goal:IsShown() then
        trk.goal:ClearAllPoints()
        trk.goal:SetPoint("TOPLEFT", trk.head, "BOTTOMLEFT", 0, -6 - nearH); trk.goal:SetPoint("TOPRIGHT", trk.head, "BOTTOMRIGHT", 0, -6 - nearH)
        nearH = nearH + 32
    end
    local route = Route()
    -- 던전 안이면 그 던전 퀘만 (밖의 퀘는 나오면 다시)
    trk.dunHidden, trk.dunName = 0, nil
    local dn = DungeonName()
    local backN = 0
    if dn then
        local only, inR = {}, {}
        for _, e in ipairs(route) do if InThisDungeon(e, dn) then only[#only + 1] = e; inR[e] = true end end
        -- 길에 안 넣은 퀘라도 이 던전 퀘면 같이 (던전에선 고르지 않아도 다 보여요)
        for _, e in ipairs(log) do
            if not inR[e] and not e.failed and InThisDungeon(e, dn) then only[#only + 1] = e end
        end
        if #only > 0 then
            trk.dunHidden, trk.dunName = math.max(0, #route - #only), dn
            route = only
            -- 나왔을 때 보고할 수 있게 이 던전 퀘를 기억 (A안 · 던전 보고 모드)
            local ids = {}
            for _, e in ipairs(only) do if e.id then ids[e.id] = true end end
            CDB.dunBack = { name = dn, ids = ids }
        end
    elseif CDB.dunBack and CDB.dunBack.ids then
        -- 던전 밖: 다 깬 던전 퀘만 (귀환 · 비행 · 지역 이동해도 그대로)
        local ids, keep, only = CDB.dunBack.ids, false, {}
        for id in pairs(ids) do if byId[id] then keep = true else ids[id] = nil end end   -- 보고했거나 포기한 건 빼요
        for _, e in ipairs(route) do if e.id and ids[e.id] and e.done then only[#only + 1] = e end end
        if keep and #only > 0 then
            trk.dunHidden = #route - #only
            backN = #only
            route = only
        else
            CDB.dunBack = nil   -- 보고할 게 없으면 원래 동선으로
        end
    end
    if backN > 0 and not DB.trkFold then
        trk.dunBand.t:SetText(ns.T("%s · 보고하기 %d"):format(CDB.dunBack.name or "던전", backN))
        trk.dunBand:ClearAllPoints()
        trk.dunBand:SetPoint("TOPLEFT", trk.head, "BOTTOMLEFT", 0, -6 - nearH); trk.dunBand:SetPoint("TOPRIGHT", trk.head, "BOTTOMRIGHT", 0, -6 - nearH)
        trk.dunBand:Show()
        nearH = nearH + 30
    else
        trk.dunBand:Hide()
    end
    trk.dunBackN = backN
    -- 던전 준비 모드 (르엘 던전이 짠 길)
    local PR
    if _G.LeelDungeonPrep then local okP, v = pcall(_G.LeelDungeonPrep); if okP and type(v) == "table" then PR = v end end
    trk.prepData = PR
    if not PR then trk.prepOff = nil end
    trk.prepMini:Hide()
    if PR and not trk.prepOff and not DB.trkFold then
        for _, r in ipairs(trk.rows) do r:Hide(); r.e = nil; r.cur = nil end
        trk.more:Hide(); trk.hint:Hide(); trk.pick:Hide(); trk.grip:Hide()
        local pp = trk.prep
        pp:ClearAllPoints()
        pp:SetPoint("TOPLEFT", trk.head, "BOTTOMLEFT", 0, -6 - nearH); pp:SetPoint("TOPRIGHT", trk.head, "BOTTOMRIGHT", 0, -6 - nearH)
        pp.t:SetText(ns.T("%s 가기 전"):format(PR.name or ""))
        pp.c:SetText(("%d / %d"):format(PR.i, PR.n))
        local bw = (trk:GetWidth() or 260) - 16
        pp.fill:SetWidth(math.max(1, bw * (PR.i - 1) / math.max(1, PR.n)))
        local y, shown = -64, 0
        local plan = PR.plan
        if plan and plan.total and plan.total > 0 then
            pp.sum:SetText(ns.T("약") .. " " .. PR.clock(plan.total) .. "  ·  " .. PR.yd(plan.yd or 0))
        else pp.sum:SetText("") end
        -- 안내 줄
        local il = 0
        local ex = PR.excl
        local exN = ex and (#(ex.lvl or {}) + #(ex.item or {}) + #(ex.no or {})) or 0
        for _, b in ipairs(pp.info) do b:Hide() end
        if exN > 0 then
            il = il + 1
            local b = pp.info[il]
            local parts = {}
            if #ex.lvl > 0 then parts[#parts + 1] = ns.T("레벨 부족") .. " " .. #ex.lvl end
            if #ex.item > 0 then parts[#parts + 1] = ns.T("던전에서 템 줍기") .. " " .. #ex.item end
            if #ex.no > 0 then parts[#parts + 1] = ns.T("지금은 못 받음") .. " " .. #ex.no end
            b.fs:SetText("|cff8a7a76×|r " .. ns.T("길에 안 넣은 퀘 %d"):format(exN) .. "  |cff8a7a76" .. table.concat(parts, " · ") .. "|r")
            b.head = ns.T("길에 안 넣은 퀘")
            b.lines = {}
            for _, k2 in ipairs({ "lvl", "item", "no" }) do
                for _, t in ipairs(ex[k2] or {}) do
                    b.lines[#b.lines + 1] = t .. "  |cff8a7a76" .. (k2 == "lvl" and ns.T("레벨 부족") or k2 == "item" and ns.T("던전에서 템 줍기") or ns.T("지금은 못 받음")) .. "|r"
                end
            end
        end
        local pe = PR.pending
        if pe and pe.n > 0 then
            il = il + 1
            local b = pp.info[il]
            b.fs:SetText("|cffffd36b?|r " .. ns.T("다른 곳에 보고할 완료 퀘 %d"):format(pe.n) .. (pe.onWay > 0 and ("  |cff8fdc9b" .. ns.T("가는 길에 %d"):format(pe.onWay) .. "|r") or ""))
            b.head = ns.T("아직 남은 일")
            b.lines = {}
            for _, q in ipairs(pe.list) do
                b.lines[#b.lines + 1] = (q.way and "|cff8fdc9b" or "") .. q.title .. "|r  |cff8a7a76" .. (q.where or "?") .. (q.who and (" · " .. q.who) or "") .. "|r"
            end
        end
        il = 0   -- 안내 두 줄은 쓰지 않아요 (퀘스트 탭 · 르엘 퀘스트 원래 목록과 겹쳐서)
        for k2 = 1, il do
            local b = pp.info[k2]
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", pp, "TOPLEFT", 0, y + 2); b:SetPoint("RIGHT", pp, "RIGHT", 0, 0)
            b:Show()
            y = y - 17
        end
        if il > 0 then y = y - 4 end
        for k = PR.i, math.min(PR.n, PR.i + 5) do
            local st = PR.steps[k]
            shown = shown + 1
            local r = pp.Row(shown)
            r.st, r.cur, r.k = st, (k == PR.i), k
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", pp, "TOPLEFT", 4, y); r:SetPoint("RIGHT", pp, "RIGHT", 0, 0)
            r.nt:SetText(k)
            -- 제목 = 어디 · 누구 · 아래 = 할 일 줄 (퀘 하나씩)
            local title = st.entrance and (ns.T("던전 입구") .. " · " .. (st.who or "")) or (st.where and (st.where .. (st.who and (" · " .. st.who) or "")) or ns.T("목표 하기 (퀘스트 목록)"))
            r.title:SetText(title)
            r.sub:SetText(st.entrance and ((r.cur and "▶ " or "") .. (st.where or "")) or "")
            r.subH = 14
            r.al:Hide()
            if not st.entrance then
                local al = r.al
                for _, l in ipairs(al.lines) do l:Hide() end
                al.more:Hide()
                al.todo = {}
                for _, a in ipairs(st.acts or {}) do if not (PR.actDone and PR.actDone(a)) then al.todo[#al.todo + 1] = a end end
                if #al.todo == 0 then al.todo = st.acts or {} end
                al:ClearAllPoints(); al:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3); al:SetWidth((trk:GetWidth() or 260) - 40)
                local alY = 0
                for li, a in ipairs(al.todo) do
                    if li > 3 then break end
                    local l = al.Line(li)
                    -- 첫 줄은 오른쪽 위 거리 고리(121m) 자리를 비워요: 「연퀘 2/3」이 거리 글씨와 겹치지 않게
                    l:ClearAllPoints(); l:SetPoint("TOPLEFT", al, "TOPLEFT", 0, -alY); l:SetPoint("RIGHT", al, "RIGHT", (li == 1 and r.cur and st.ui) and -78 or 0, 0)
                    local vc = a.k == "accept" and { 0.29, 0.22, 0.09, 1, 0.85, 0.42 } or a.k == "turnin" and { 0.12, 0.23, 0.16, 0.55, 0.89, 0.65 } or { 0.12, 0.23, 0.29, 0.62, 0.85, 0.94 }
                    l.c:SetText(PR.verb and PR.verb(a.k) or a.k); l.c:SetTextColor(vc[4], vc[5], vc[6])
                    l.cb:SetVertexColor(vc[1], vc[2], vc[3], 1); l.cb:SetWidth((l.c:GetStringWidth() or 24) + 10)
                    l.t:SetText(a.title or "?")
                    l.tag:SetText(a.cp and ns.T("연퀘 %d/%d"):format(a.cp[1], a.cp[2]) or "")
                    l:Show()
                    alY = alY + 17
                    -- 「하기」: 뭘 해야 하는지 한두 줄 (지금 단계만 · 받은 퀘는 남은 목표, 아니면 Questie 글)
                    local what = r.cur and a.k == "do" and PR.todo and PR.todo(a)
                    if what and what ~= "" then
                        l.o:ClearAllPoints(); l.o:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 6, -1)
                        l.o:SetWidth(math.max(60, (trk:GetWidth() or 260) - 50))
                        l.o:SetText(what); l.o:Show()
                        alY = alY + math.min(28, math.max(13, (l.o:GetStringHeight() or 13))) + 3
                    else
                        l.o:Hide()
                    end
                end
                local nL = math.min(3, #al.todo)
                r.subH = alY
                if #al.todo > 3 then
                    al.more:ClearAllPoints(); al.more:SetPoint("TOPLEFT", al, "TOPLEFT", 4, -alY)
                    al.more:SetText(ns.T("+%d개 더"):format(#al.todo - 3)); al.more:Show()
                    r.subH = r.subH + 14
                end
                -- 걸어가는 구간 안내 (가까운 아는 비행 지점 등) · 지금 단계만
                local altT = r.cur and PR.plan and PR.plan[PR.i] and PR.plan[PR.i].alt
                if altT and #al.todo <= 3 then
                    al.more:ClearAllPoints(); al.more:SetPoint("TOPLEFT", al, "TOPLEFT", 4, -alY)
                    al.more:SetText("|cffe8c98a" .. altT .. "|r"); al.more:Show()
                    r.subH = r.subH + 14
                end
                al:SetHeight(math.max(1, r.subH))
                al:Show()
            end
            r.bg:SetShown(r.cur)
            local nav = r.cur and st.ui and true or false
            r.ring:SetShown(nav); r.dist:SetShown(nav); if not nav then r.distKo:Hide(); r.dist:SetText("") end
            local tw = (trk:GetWidth() or 260) - 40 - (nav and 76 or 0)
            r.title:SetWidth(tw); r.sub:SetWidth((trk:GetWidth() or 260) - 40 - (nav and 76 or 0))
            r:SetAlpha(r.cur and 1 or 0.72)
            local pl = r.cur and plan and plan[k]
            local chipH = 0
            local sw = r.sw
            sw:Hide()
            local onlyWalk = pl and pl.segs and #pl.segs == 1 and pl.segs[1].kind == "walk"
            if pl and pl.segs and #pl.segs > 0 and not onlyWalk then
                local W = (trk:GetWidth() or 260) - 34 - 8
                local tH = (r.title:GetStringHeight() or 16) + 3 + (r.subH or 14) + 2
                sw:ClearAllPoints(); sw:SetPoint("TOPLEFT", r, "TOPLEFT", 28, -tH); sw:SetWidth(W)
                local n = #pl.segs + 1
                local gap = (W - 14) / math.max(1, n - 1)
                local LY = -19   -- 선 높이 (위에 구간 글 · 아래에 역 이름)
                sw.base:ClearAllPoints(); sw.base:SetPoint("LEFT", sw, "TOPLEFT", 7, LY); sw.base:SetWidth(W - 14)
                sw.cur:ClearAllPoints(); sw.cur:SetPoint("LEFT", sw, "TOPLEFT", 7, LY); sw.cur:SetWidth(math.max(1, gap))
                for _, t in ipairs(sw.dots) do t:Hide() end
                for _, t in ipairs(sw.names) do t:Hide() end
                for _, t in ipairs(sw.segs) do t:Hide() end
                local many = n > 6
                for i = 1, n do
                    local x = 7 + (i - 1) * gap
                    local d = sw.Dot(i)
                    d:ClearAllPoints(); d:SetPoint("CENTER", sw, "TOPLEFT", x, LY)
                    local me = i == 1
                    d.rim:SetVertexColor(unpack(me and { 1, 1, 1 } or { 0.79, 0.59, 0.24 }))
                    d.in_:SetVertexColor(unpack(me and P.acc or { 0.11, 0.08, 0.075 }))
                    local nm
                    if me then nm = ns.T("나")
                    elseif i == n then nm = st.who or st.where or ""
                    else nm = pl.segs[i - 1].stop or "" end
                    d.tip = (i > 1 and pl.segs[i - 1].text) or nil
                    if i == n then d.tip = (d.tip and (d.tip .. "\n") or "") .. (st.where or "") .. (st.who and (" · " .. st.who) or "") end
                    d:Show()
                    if not many or me or i == n then
                        local f = sw.Name(i)
                        f:SetWidth(math.max(30, gap + 6)); f:SetText(nm)
                        f:ClearAllPoints()
                        if i == n then f:SetJustifyH("RIGHT"); f:SetPoint("TOPRIGHT", sw, "TOPLEFT", x + 7, LY - 9)
                        elseif me then f:SetJustifyH("LEFT"); f:SetPoint("TOPLEFT", sw, "TOPLEFT", x - 7, LY - 9)
                        else f:SetJustifyH("CENTER"); f:SetPoint("TOP", sw, "TOPLEFT", x, LY - 9) end
                        f:SetTextColor(unpack(me and { 1, 0.84, 0.88 } or P.tx2))
                        f:Show()
                    end
                    if i < n then
                        local sg = pl.segs[i]
                        local lab
                        if sg.kind == "fly" then lab = ns.T("비행") .. " " .. PR.clock(sg.t or 0)
                        elseif sg.kind == "boat" then lab = (sg.zep and ns.T("비행선") or ns.T("배")) .. " " .. PR.clock(sg.t or 0)
                        elseif sg.kind == "hearth" then lab = ns.T("귀환석")
                        elseif sg.kind == "far" then lab = ns.T("다른 대륙")
                        else lab = sg.short or "" end   -- 걷기: 거리 (지금 구간은 링처럼 실시간)
                        local f = sw.Seg(i)
                        f:SetWidth(math.max(28, gap - 4)); f:SetText(lab)
                        f:SetTextColor(unpack(i == 1 and { 1, 0.84, 0.88 } or { 0.75, 0.66, 0.63 }))
                        f:ClearAllPoints(); f:SetPoint("BOTTOM", sw, "TOPLEFT", x + gap / 2, LY + 4)
                        f:Show()
                    end
                end
                sw:Show()
                chipH = 40
            end
            -- 입구 단계 · 안에서 받을 퀘
            local inb = r.inb
            inb:Hide()
            local inH = 0
            if st.entrance and type(st.inside) == "table" and #st.inside > 0 then
                local W = (trk:GetWidth() or 260) - 34 - 4
                local tH = (r.title:GetStringHeight() or 16) + 3 + (r.subH or 14) + 4 + (chipH > 0 and (chipH + 4) or 0)
                inb:ClearAllPoints(); inb:SetPoint("TOPLEFT", r, "TOPLEFT", 28, -tH); inb:SetWidth(W)
                inb.h:SetText(ns.T("안에서 받기 %d · 번호 = 르엘 지도 우두머리"):format(#st.inside))
                for _, l in ipairs(inb.lines) do l:Hide() end
                local y = -20
                for li, q in ipairs(st.inside) do
                    if li > 5 then break end
                    local l = inb.Line(li)
                    l:ClearAllPoints(); l:SetPoint("TOPLEFT", inb, "TOPLEFT", 8, y); l:SetPoint("RIGHT", inb, "RIGHT", -2, 0)
                    -- 번호 = 금테 · 못 찾으면 보라 「?」
                    local hasN = q.boss and true or false
                    l.c:Show(); l.r:Show()
                    l.n:SetText(hasN and q.boss or "?")
                    l.r:SetDesaturated(not hasN); l.r:SetVertexColor(unpack(hasN and { 1, 1, 1 } or { 0.75, 0.62, 1 }))
                    l.c:SetVertexColor(unpack(hasN and { 0.165, 0.11, 0.07 } or { 0.14, 0.1, 0.2 }))
                    l.n:SetTextColor(unpack(hasN and { 1, 0.906, 0.64 } or { 0.84, 0.77, 1 }))
                    l.t:ClearAllPoints(); l.t:SetPoint("LEFT", l, "LEFT", 20, 0); l.t:SetPoint("RIGHT", l.k, "LEFT", -4, 0)
                    l.t:SetText(q.title or "?")
                    l.k:SetText(q.after and ns.T("앞 퀘 보고 뒤") or q.item and ns.T("템 줍기") or "")
                    l:Show()
                    y = y - 18
                end
                inH = -y + 4
                inb:SetHeight(inH)
                inb:Show()
            end
            local rh = math.max(36, math.ceil((r.title:GetStringHeight() or 16) + 3 + (r.subH or 14) + (chipH > 0 and (chipH + 4) or 0) + (inH > 0 and (inH + 6) or 0)))
            r:SetHeight(rh)
            r:Show()
            y = y - rh - 6
        end
        for i = shown + 1, #pp.rows do pp.rows[i]:Hide() end
        pp:SetHeight(-y)
        pp:Show()
        trk.count:SetText("")   -- 숫자는 분홍 띠에만 (두 번 안 나오게)
        local h = 38 + nearH + 6 - y + 6
        ns.TrkH(h); trk.contentH = h
        return
    end
    trk.prep:Hide()
    if PR and not DB.trkFold then
        trk.prepMini.t:SetText(ns.T("%s 가기 전 · %d / %d"):format(PR.name or "", PR.i, PR.n))
        trk.prepMini:ClearAllPoints()
        trk.prepMini:SetPoint("TOPLEFT", trk.head, "BOTTOMLEFT", 0, -6 - nearH); trk.prepMini:SetPoint("TOPRIGHT", trk.head, "BOTTOMRIGHT", 0, -6 - nearH)
        trk.prepMini:Show()
        nearH = nearH + 30
    end
    local total = math.max(CDB.total or #route, #route)
    for _, r in ipairs(trk.rows) do r:Hide(); r.e = nil; r.cur = nil end
    trk.more:Hide()
    trk.miniV:SetShown(DB.trkFold and true or false)
    if #route == 0 then
        local m = PlayerMap()
        local here, done = 0, 0
        for _, e in ipairs(log) do
            if e.done then done = done + 1 elseif InZone(e, m) then here = here + 1 end
        end
        trk.count:SetText("")
        trk.grip:Hide()
        if DB.trkFold then trk.hint:Hide(); trk.pick:Hide(); ns.TrkH(30 + bandH) return end
        trk.hint:SetText(ns.T("%s\n여기서 할 퀘 %d개 · 완료 %d개"):format(MapName(m) or ZoneText(), here, done))
        trk.hint:ClearAllPoints(); trk.hint:SetPoint("TOPLEFT", trk.head, "BOTTOMLEFT", 0, -10 - nearH); trk.hint:SetPoint("RIGHT", 0, 0)
        trk.hint:Show()
        trk.pick:ClearAllPoints(); trk.pick:SetPoint("TOPLEFT", trk.hint, "BOTTOMLEFT", 0, -8); trk.pick:Show()
        ns.TrkH(110 + nearH)
        trk.contentH = 110 + nearH
        return
    end
    trk.hint:Hide(); trk.pick:Hide()
    local doneN = math.max(0, total - #route)
    trk.count:SetText(("%d / %d"):format(doneN + 1, total))
    if DB.trkFold then ns.TrkH(30 + bandH); trk.grip:Hide() return end

    trk.offset = 0
    local y = -38 - nearH
    local shown = 0
    local W = trk:GetWidth()
    local room = DB.trkH or 100000
    local maxq = DB.trkH and 99 or MAXQ        -- 길이를 직접 정했으면 개수 제한 없이 채워요
    -- 같은 NPC 반납은 한 상자로 (C안)
    local items, npcItem = {}, {}
    for i, e in ipairs(route) do
        local npc = DB.groupTurnin ~= false and TurnNpc(e)
        if npc and npcItem[npc] then
            table.insert(npcItem[npc].group, e)
        else
            local it = { e = e, idx = i }
            if npc then it.group = { e }; it.npc = npc; npcItem[npc] = it end
            items[#items + 1] = it
        end
    end
    -- 다 반납이면 위 숫자를 「반납 5 · 들를 곳 3」으로 (줄 수와 퀘 수가 달라 헷갈리지 않게)
    do
        local allG, nq = #items > 0, 0
        for _, it in ipairs(items) do if it.group then nq = nq + #it.group else allG = false end end
        if allG and nq > #items then trk.count:SetText(ns.T("반납 %d · 들를 곳 %d"):format(nq, #items)) end
    end
    local nearG = (DB.groupTurnin ~= false) and NearTurnins() or nil
    for k = 1, math.min(#items, maxq) do
        local it = items[k]
        local i = it.idx
        local e = it.e
        local need = 20 + math.max(1, it.group and math.min(#it.group, 5) or (e.done and 1 or #e.objs)) * 15 + 8
        if shown > 0 and (-y + need + 22) > room then break end
        shown = shown + 1
        local r = trk.rows[shown] or MakeRow(shown)
        r.e = e
        r.group = it.group
        r.cur = (k == 1)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", trk, "TOPLEFT", 0, y); r:SetWidth(W)
        -- 번호
        if e.done then
            r.disc:Hide(); r.edge:Hide(); r.nt:SetText(""); r.qi:Show()
        else
            r.disc:Show(); r.edge:Show(); r.qi:Hide()
            r.disc:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1); r.nt:SetText(doneN + i)
        end
        r.glow:SetShown(r.cur)
        -- 이름 (보고할 퀘는 노란 글씨)
        local isNew = false
        for _, ge in ipairs(it.group or { e }) do
            if newAt[ge.id] and (GetTime() - newAt[ge.id]) < 60 then isNew = true end
        end
        if it.group then
            r.title:SetText(ns.T("%s에게 반납"):format(it.npc) .. "  |cffe8c98a" .. ns.T("퀘 %d개"):format(#it.group) .. "|r" .. (isNew and " |cff8fdc9b새 반납|r" or ""))
        else
            r.title:SetText(isNew and (e.title .. " |cff8fdc9b새 퀘|r") or e.title)
        end
        if e.done then r.title:SetTextColor(YEL[1], YEL[2], YEL[3]) else r.title:SetTextColor(P.tx[1], P.tx[2], P.tx[3]) end
        local dt, dk, dc = Diff(e)
        r.diff:Set(dt, dc or dk)
        r.diff:SetShown(not it.group)
        r.boxF:SetShown(it.group and true or false)
        if it.group then
            local hot = r.cur or (nearG and nearG.npc == it.npc)
            r.boxF:Paint(hot)
            r.boxF:SetAlpha((hot or k <= 2) and 1 or 0.75)
        end
        r.stamp:SetShown(e.done and not it.group and not (stampFx and stampFx.id == e.id and stampFx.big) and true or false)
        local diffW = it.group and 0 or (r.diff:GetWidth() + 8)
        -- 같은 퀘 파티원 얼굴 + 진행 고리 (파티일 때만 · 반납 상자는 빼요)
        r.faces = r.faces or {}
        local pm0 = (not it.group and DB.partyFaces ~= false and ns.PQ and ns.PQ.Of(e)) or {}
        local pm = pm0
        if DB.partyHideDone then   -- 허브: 다 한 파티원은 얼굴 숨기기
            pm = {}
            for _, m in ipairs(pm0) do if (ns.PQ.Ratio(m, e.id)) ~= 1 then pm[#pm + 1] = m end end
        end
        local faceW = 0
        for fi = 1, 4 do
            local fc, m = r.faces[fi], pm[fi]
            if m then
                if not fc then fc = FaceRing(r); r.faces[fi] = fc end
                local c = ns.PQ.ClassCol(m.cls)
                fc.disc:SetVertexColor(c[1], c[2], c[3], 1)
                fc.fs:SetText(m.name:match("^[%z\1-\127\194-\244][\128-\191]*") or "")
                fc.m, fc.e = m, e
                local pr = ns.PQ.Ratio(m, e.id)
                fc:SetProgress(pr)
                if DB.partyRing == false then fc.cR:Hide(); fc.cL:Hide(); fc.track:SetVertexColor(0, 0, 0, 0) end
                fc:ClearAllPoints()
                fc:SetPoint("LEFT", r.stamp:IsShown() and r.stamp or (it.group and r.title or r.diff), "RIGHT", 6 + (fi - 1) * 22, 0)
                fc:Show()
                faceW = faceW + 22
            elseif fc then
                fc:Hide(); fc.m, fc.e = nil, nil
            end
        end
        if faceW > 0 then faceW = faceW + 4 end
        r.title:SetWidth(math.min(r.title:GetStringWidth() + 2, W - 28 - diffW - faceW - (r.cur and 82 or 0) - ((e.done and not it.group) and 24 or 0)))
        r.ring:SetShown(r.cur and true or false); r.dist:SetShown(r.cur and true or false)
        if not r.cur then r.distKo:Hide() end
        if not r.cur then r.dist:SetText("") end
        -- 목표 줄
        local live = GoalLive(e)
        -- 반납 상자 안에서는 초록 반짝을 안 써요 (노란 상자와 색이 섞여서)
        r.hl:SetShown(live and not it.group and true or false); r.hlBar:SetShown(live and not it.group and true or false)
        local lines = {}
        if it.group then
            -- 상자: 퀘 이름들 한 줄 + NPC 앞이면 안내
            -- 퀘 이름 한 줄씩 (4개 넘으면 「+n개 더」)
            for gi, ge in ipairs(it.group) do
                if gi > 4 and #it.group > 5 then lines[#lines + 1] = { ns.T("+%d개 더"):format(#it.group - 4), true }; break end
                lines[#lines + 1] = { "· " .. ge.title, false }
            end
            if nearG and nearG.npc == it.npc and nearG.d < 15 then
                lines[#lines + 1] = { #it.group > 1 and ns.T("▶ 말 걸면 %d개 다 반납할 수 있어요"):format(#it.group) or "▶ 말 걸면 반납할 수 있어요", false, "next" }
            end
        elseif e.done then
            local g = guide[e.key]
            if live then
                for _, o in ipairs(e.objs) do
                    local t = (o.have and o.need) and ("%s %d/%d"):format(o.text, o.have, o.need) or o.text
                    lines[#lines + 1] = { "· " .. t, true, "strike" }
                end
                lines[#lines + 1] = { "▶ 이제 반납하러 가요", false, "next" }
            else
                lines[1] = { "· " .. Progress(e), false }
            end
        else
            local nextMarked = false
            for _, o in ipairs(e.objs) do
                local t = (o.have and o.need) and ("%s %d/%d"):format(o.text, o.have, o.need) or o.text
                if live and o.done then
                    lines[#lines + 1] = { "· " .. t, true, "strike" }
                elseif live and not o.done and not nextMarked then
                    nextMarked = true
                    lines[#lines + 1] = { "▶ 이제 이거: " .. t, false, "next" }
                else
                    lines[#lines + 1] = { "· " .. t, o.done }
                end
            end
            if #lines == 0 then lines[1] = { "· " .. Progress(e), false } end
        end
        -- 시간 제한 퀘: 맨 위에 "남은 시간" (다 하고 반납하러 갈 때도 · 반납 상자는 제일 급한 것)
        do
            local exp
            for _, ge in ipairs(it.group or { e }) do
                if ge.timeExp and (not exp or ge.timeExp < exp) then exp = ge.timeExp end
            end
            if exp then table.insert(lines, 1, { ns.LQTimeLeftText(exp), false, "timer", exp }) end
        end
        -- 목표 줄: 길면 다음 줄로 넘겨요 (잘리지 않게)
        local oy = 20
        for j, l in ipairs(lines) do
            local fs = ObjLine(r, j)
            fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", r, "TOPLEFT", 30, -oy); fs:SetWidth(W - 34)
            fs:SetText(l[1])
            fs.timeExp = (l[3] == "timer") and l[4] or nil
            if l[3] == "strike" then fs:SetTextColor(0.56, 0.86, 0.61)
            elseif l[3] == "next" then fs:SetTextColor(P.accHi[1], P.accHi[2], P.accHi[3])
            elseif l[2] then fs:SetTextColor(0.54, 0.48, 0.46) else fs:SetTextColor(0.9, 0.84, 0.82) end
            fs:Show()
            -- 다 찬 목표에 가로줄
            if l[3] == "strike" then
                local sw = 60
                pcall(function() local v = fs:GetStringWidth(); if type(v) == "number" then sw = v end end)
                fs.strike:ClearAllPoints(); fs.strike:SetPoint("TOPLEFT", fs, "TOPLEFT", 10, -7)
                fs.strike:SetWidth(math.max(4, math.min(sw, W - 34) - 10)); fs.strike:Show()
            else
                fs.strike:Hide()
            end
            oy = oy + math.max(15, math.ceil(fs:GetStringHeight() or 13) + 3)
        end
        for j = #lines + 1, #r.objs do r.objs[j]:Hide(); r.objs[j].strike:Hide(); r.objs[j].timeExp = nil end
        local h = oy + 8
        -- 실제 높이로 다시 확인: 공간을 넘으면 이 퀘는 "+ N개 더"로
        if shown > 1 and (-y + h + 22) > room then
            r:Hide(); shown = shown - 1
            break
        end
        r:SetHeight(h)
        r:Show()
        y = y - h - (it.group and 6 or 0)     -- 반납 줄끼리 붙지 않게 조금 띄워요
    end
    local rest = 0
    for k = shown + 1, #items do rest = rest + (items[k].group and #items[k].group or 1) end
    -- 보류 (물어봤는데 안 넣은 위험한 퀘)
    local held, heldName = 0, nil
    for id in pairs(CDB.held or {}) do
        local he = byId[id]
        if he and not Sel()[id] then held = held + 1; heldName = heldName or he.title else CDB.held[id] = nil end
    end
    local moreTxt = rest > 0 and ns.T("+ %d개 더"):format(rest) or nil
    if (trk.dunHidden or 0) > 0 then
        local h = (trk.dunBackN or 0) > 0 and ns.T("|cff9a8a86다른 퀘 %d개는 다 보고하면 다시 보여요|r"):format(trk.dunHidden)
            or ns.T("|cff9a8a86던전 밖 퀘 %d개는 나오면 다시 보여요|r"):format(trk.dunHidden)
        moreTxt = moreTxt and (moreTxt .. "   " .. h) or h
    end
    -- (보류 퀘는 아래 "그 밖의 퀘"에 다 나와요)
    if moreTxt then
        trk.more:ClearAllPoints(); trk.more:SetPoint("TOPLEFT", trk, "TOPLEFT", 0, y - 2)
        trk.more:SetText(moreTxt)
        trk.more:Show()
        y = y - 18
    end
    trk.contentH = -y + 4
    -- 길이를 직접 정했으면 창 높이 = 정한 길이 (손잡이도 그 끝에), 아니면 내용만큼
    if DB.trkH then
        ns.TrkH(math.max(-y + 4, DB.trkH))
    else
        ns.TrkH(-y + 4)
    end
    trk.grip:ClearAllPoints(); trk.grip:SetPoint("BOTTOMRIGHT", trk, "BOTTOMRIGHT", 4, -4); trk.grip:Show()
end

-- 시간 제한 퀘: 추적창 "남은 시간" 줄을 1초마다 다시 셈
do
    local tick = CreateFrame("Frame")
    local acc = 0
    tick:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        if acc < 1 then return end
        acc = 0
        if not (trk and trk.rows and trk:IsVisible()) then return end
        for _, r in ipairs(trk.rows) do
            if r:IsShown() and r.objs then
                for _, fs in ipairs(r.objs) do
                    if fs.timeExp and fs:IsShown() then fs:SetText(ns.LQTimeLeftText(fs.timeExp)) end
                end
            end
        end
    end)
end

----------------------------------------------------------------------
-- 추적창 "그 밖의 퀘": 길에 안 든 퀘도 한 줄씩 다 (회색 · 다른 지역 · 반납 · 실패 포함)
--   클릭: 지도에서 그 퀘 · Shift+클릭: 자세히 보기 · Ctrl+클릭: 길에 넣기 · 머리를 누르면 접기/펴기 (기억)
----------------------------------------------------------------------
do
    local base = RefreshTracker
    local ORH = 19
    local function OtherRow(i)
        trk.oRows = trk.oRows or {}
        local r = trk.oRows[i]
        if r then return r end
        r = CreateFrame("Button", nil, trk); r:SetHeight(ORH)
        r.dot = r:CreateTexture(nil, "ARTWORK"); r.dot:SetTexture(MEDIA .. "circle"); r.dot:SetSize(7, 7); r.dot:SetPoint("LEFT", 8, 0)
        r.t = Font(r, 12, P.tx); r.t:SetPoint("LEFT", r.dot, "RIGHT", 7, 0); r.t:SetJustifyH("LEFT"); r.t:SetWordWrap(false)
        r.t:SetShadowColor(0, 0, 0, 1)
        r.lv = Font(r, 10.5, P.tx2); r.lv:SetPoint("LEFT", r.t, "RIGHT", 5, 0); r.lv:SetShadowColor(0, 0, 0, 1)
        r.p = Font(r, 11, DIM); r.p:SetPoint("RIGHT", -2, 0); r.p:SetJustifyH("RIGHT"); r.p:SetWordWrap(false); r.p:SetShadowColor(0, 0, 0, 1)
        local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
        r:RegisterForClicks("LeftButtonUp")
        r:SetScript("OnClick", function(self)
            local e = self.e
            if not e then return end
            if IsShiftKeyDown() and e.id then
                OpenQuestDetail(e)
            elseif IsControlKeyDown() and e.id and not e.failed then
                CDB.mode = "manual"; Sel()[e.id] = true
                if board and board.Rebuild then board.Rebuild(true)
                else CDB.route = BuildOrder(); CDB.total = #CDB.route; RefreshTracker(); RefreshBoard() end
                Print(e.title .. " 퀘를 길에 넣었어요. (직접 고르기)")
            else
                ShowQuest(e)
            end
        end)
        r:SetScript("OnEnter", function(self)
            local e = self.e
            if not e then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            ns.T.Set(GameTooltip, e.title, 1, 0.84, 0.88)
            ns.T.Add(GameTooltip, ns.T("레벨 %d · %s"):format(e.level or 0, ZoneKey(e)), 0.84, 0.63, 0.61)
            if e.failed then ns.T.Add(GameTooltip, "실패했어요. 퀘판에서 [포기]하고 다시 받아요.", 1, 0.56, 0.56, true)
            else
                for _, o in ipairs(e.objs or {}) do
                    local t = (o.have and o.need) and ("%s %d/%d"):format(o.text, o.have, o.need) or o.text
                    ns.T.Add(GameTooltip, "· " .. t, o.done and 0.56 or 0.9, o.done and 0.86 or 0.84, o.done and 0.61 or 0.82)
                end
            end
            ns.T.Add(GameTooltip, "클릭: 지도에서 보기 · Shift+클릭: 자세히 보기" .. (e.failed and "" or " · Ctrl+클릭: 길에 넣기"), 0.75, 0.75, 0.75)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        trk.oRows[i] = r
        return r
    end
    RefreshTracker = function(...)
        base(...)
        if not trk then return end
        for _, r in ipairs(trk.oRows or {}) do r:Hide(); r.e = nil end
        if trk.oHead then trk.oHead:Hide() end
        if trk.oMore then trk.oMore:Hide() end
        if DB.trkFold or not trk:IsShown() then return end
        if trk.prep and trk.prep:IsShown() then return end   -- 던전 준비 모드에선 「그 밖의 퀘」도 숨겨요
        local inRoute = {}
        for _, id in ipairs(CDB.route or {}) do inRoute[id] = true end
        local here = MapName(PlayerMap()) or ZoneText()
        local list = {}
        for _, e in ipairs(log) do
            if e.id and not inRoute[e.id] then list[#list + 1] = e end
        end
        if #list == 0 then return end
        table.sort(list, function(a, b)
            local fa, fb = a.failed and 1 or 0, b.failed and 1 or 0
            if fa ~= fb then return fa < fb end
            local ha, hb = (ZoneKey(a) == here) and 0 or 1, (ZoneKey(b) == here) and 0 or 1
            if ha ~= hb then return ha < hb end
            local da, db_ = a.done and 0 or 1, b.done and 0 or 1
            if da ~= db_ then return da < db_ end
            if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
            return (a.title or "") < (b.title or "")
        end)
        local W = trk:GetWidth()
        local y = -(trk.contentH or trk:GetHeight()) - 2
        -- 머리: "그 밖의 퀘 N ▾" + 가는 줄
        if not trk.oHead then
            local h = CreateFrame("Button", nil, trk); h:SetHeight(18)
            h.fs = Font(h, 11, DIM); h.fs:SetPoint("LEFT", 2, 0); h.fs:SetShadowColor(0, 0, 0, 1)
            h.ln = h:CreateTexture(nil, "ARTWORK"); h.ln:SetTexture(WHITE); h.ln:SetHeight(1)
            h.ln:SetPoint("LEFT", h.fs, "RIGHT", 8, 0); h.ln:SetPoint("RIGHT", 0, 0); h.ln:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 0.18)
            h:SetScript("OnClick", function() DB.trkOtherFold = not DB.trkOtherFold; RefreshTracker() end)
            h:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_LEFT"); ns.T.Set(GameTooltip, "그 밖의 퀘")
                ns.T.Add(GameTooltip, "길에 안 든 받은 퀘예요. 눌러서 접기 / 펴기", 0.85, 0.85, 0.85, true); GameTooltip:Show()
            end)
            h:SetScript("OnLeave", function() GameTooltip:Hide() end)
            trk.oHead = h
            trk.oMore = Font(trk, 11, DIM); trk.oMore:SetJustifyH("LEFT"); trk.oMore:SetShadowColor(0, 0, 0, 1)
        end
        local h = trk.oHead
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", trk, "TOPLEFT", 0, y); h:SetWidth(W)
        h.fs:SetText(ns.T("그 밖의 퀘 %d  |cff8a7a76%s|r"):format(#list, DB.trkOtherFold and "· 펴기" or "· 접기"))
        h:Show()
        y = y - 20
        if not DB.trkOtherFold then
            -- 길이를 정해 둔 창이어도 그 밖의 퀘는 10줄까지 보여요 (창이 그만큼 길어져요)
            local cap = DB.trkOtherMax or 10
            local n = math.min(#list, cap)
            if n < #list and n > 1 then n = n - 1 end   -- "+N 더" 줄 자리
            for i = 1, n do
                local e = list[i]
                local r = OtherRow(i)
                r.e = e
                r:ClearAllPoints(); r:SetPoint("TOPLEFT", trk, "TOPLEFT", 0, y); r:SetWidth(W)
                local dt, dk, dc = Diff(e)
                local kind = dc or dk
                local col = (kind == "grey") and { 0.6, 0.58, 0.57 } or ((COL[kind] or COL.mid)[2])
                local tc = P.tx
                local right = ""
                if e.failed then
                    col = { 1, 0.56, 0.56 }; tc = { 0.85, 0.62, 0.62 }; right = "|cffff8f8f실패|r"
                elseif e.done then
                    col = YEL; tc = YEL
                    local npc = TurnNpc(e)
                    right = (ZoneKey(e) ~= here) and ZoneKey(e) or (npc or "반납")
                elseif ZoneKey(e) ~= here then
                    right = ZoneKey(e)
                else
                    for _, o in ipairs(e.objs or {}) do
                        if not o.done then right = (o.have and o.need) and ("%d/%d"):format(o.have, o.need) or ""; break end
                    end
                end
                if kind == "grey" and not e.done and not e.failed then tc = { 0.72, 0.69, 0.68 } end
                r.dot:SetVertexColor(col[1], col[2], col[3], 1)
                r.t:SetText(e.done and ("반납 · " .. e.title) or e.title)
                r.t:SetTextColor(tc[1], tc[2], tc[3])
                r.lv:SetText((dt or ""):gsub("^Lv ", ""))
                r.lv:SetTextColor(col[1], col[2], col[3])
                r.p:SetText(right)
                local pw = r.p:GetStringWidth() or 0
                local lw = r.lv:GetStringWidth() or 0
                r.t:SetWidth(0)
                r.t:SetWidth(math.max(40, math.min(r.t:GetStringWidth() + 2, W - 22 - lw - 5 - pw - 10)))
                r:Show()
                y = y - ORH
            end
            if #list > n then
                trk.oMore:ClearAllPoints(); trk.oMore:SetPoint("TOPLEFT", trk, "TOPLEFT", 8, y - 3)
                trk.oMore:SetText(ns.T("+ %d개 더 (퀘판에서 보기)"):format(#list - n)); trk.oMore:Show()
                y = y - 18
            end
        end
        ns.TrkH(math.max(-y + 4, DB.trkH or 0))
    end
end

----------------------------------------------------------------------
-- 퀘 템 바로 쓰기: Leel Quest 창 줄 왼쪽에 템 단추 (물주머니 같은 퀘 템)
--   게임 보호 단추라 전투 중엔 자리 · 템을 못 바꿔요 → 전투가 끝나면 맞춰요
----------------------------------------------------------------------
do
    local function SpecialItem(e)
        if not (e and e.index and GetQuestLogSpecialItemInfo) then return end
        local ok, link, icon = pcall(GetQuestLogSpecialItemInfo, e.index)
        if ok and link then return link, icon end
    end
    local function UseBtn(r)
        if r.useBtn then return r.useBtn end
        local b = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
        b:SetSize(24, 24)
        b:RegisterForClicks("AnyUp", "AnyDown")
        b:SetAttribute("type", "item")
        b:SetFrameStrata("MEDIUM")
        b.edge = b:CreateTexture(nil, "BACKGROUND"); b.edge:SetTexture(WHITE)
        b.edge:SetPoint("TOPLEFT", -2, 2); b.edge:SetPoint("BOTTOMRIGHT", 2, -2); b.edge:SetVertexColor(1, 0.82, 0.23, 1)
        b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate"); b.cd:SetAllPoints()
        b:SetScript("OnEnter", function(self)
            if not self.link then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetHyperlink(self.link)
            ns.T.Add(GameTooltip, "누르면 바로 써요", 1, 0.7, 0.76); GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:Hide()
        r.useBtn = b
        return b
    end
    local function Sync()
        if not trk or InCombatLockdown() then return end
        if not trk.useHooked then
            trk.useHooked = true
            trk:HookScript("OnHide", function()
                if InCombatLockdown() then return end
                for _, r in ipairs(trk.rows or {}) do if r.useBtn then r.useBtn:Hide() end end
            end)
            trk:HookScript("OnShow", function() C_Timer.After(0, Sync) end)
        end
        for _, r in ipairs(trk.rows or {}) do
            local link, icon
            if r:IsShown() and r.e and not r.group and trk:IsShown() and not DB.trkFold then link, icon = SpecialItem(r.e) end
            if link then
                local b = UseBtn(r)
                b.link = link
                b:SetAttribute("item", link)
                b.icon:SetTexture(icon)
                -- 줄에 직접 붙이면 그 줄 · 목록 창까지 게임 보호를 받아서 전투 중에 못 숨기고 못 늘려요
                --   → 화면 기준 자리로 붙여요 (전투 밖에서 줄 자리를 보고 맞춰요)
                local left, top = r:GetLeft(), r:GetTop()
                if left and top then
                    local k = r:GetEffectiveScale() / UIParent:GetEffectiveScale()
                    b:ClearAllPoints(); b:SetPoint("RIGHT", UIParent, "BOTTOMLEFT", (left - 8) * k, (top - 10) * k)
                end
                b:Show()
                if r.e.index and GetQuestLogSpecialItemCooldown then
                    local ok, st, du, en = pcall(GetQuestLogSpecialItemCooldown, r.e.index)
                    if ok and st and CooldownFrame_Set then CooldownFrame_Set(b.cd, st, du or 0, en) end
                end
            elseif r.useBtn then
                r.useBtn:Hide()
            end
        end
    end
    local orig = RefreshTracker
    RefreshTracker = function(...)
        orig(...)
        Sync()
    end
    local ev2 = CreateFrame("Frame")
    ev2:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev2:SetScript("OnEvent", function() Sync() end)
    -- 목록 창을 옮기거나 줄이 바뀌면 단추도 따라가게 (전투 밖 · 0.5초마다)
    local acc = 0
    ev2:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        if acc < 0.5 then return end
        acc = 0
        if trk and trk:IsShown() and not InCombatLockdown() then Sync() end
    end)
end

----------------------------------------------------------------------
-- 세계 지도 · 미니맵 위 분홍 점선 길 (따라가는 중일 때만)
----------------------------------------------------------------------
ns.LQPrepOn = function() return trk and trk.prepData and not trk.prepOff and true or false end   -- (main 지역 변수 200개 한도 때문에 ns 에)
local function RoutePoints(m)
    -- { {x, y, n, done}, ... }  지도 % (위치 아는 것만)
    -- 던전 준비 모드: 르엘 던전이 짠 길 (비행 조련사 · 타는 곳 · 퀘 주는 사람 · 다음 단계들)
    if ns.LQPrepOn() and trk.prepData.points then
        local okP, pts = pcall(trk.prepData.points, m)
        if okP and type(pts) == "table" then return pts end
    end
    local out = {}
    local doneN = math.max(0, (CDB.total or 0) - #Route())
    for i, e in ipairs(Route()) do
        local x, y = QuestPos(e, m)
        if x then out[#out + 1] = { x, y, doneN + i, e.done, e } end
    end
    return out
end

local function DotPool(owner, layerFrame, size)
    owner.dots = owner.dots or {}
    owner.marks = owner.marks or {}
    owner.nd, owner.nm = 0, 0
    function owner:Dot(x, y, at)
        self.nd = self.nd + 1
        local d = self.dots[self.nd]
        if not d then
            d = layerFrame:CreateTexture(nil, "OVERLAY", nil, 1); d:SetTexture(MEDIA .. "circle")
            d:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 0.95); self.dots[self.nd] = d
        end
        d:SetSize(size, size)
        d:ClearAllPoints(); d:SetPoint("CENTER", layerFrame, at or "TOPLEFT", x, y); d:Show()
        return d
    end
    function owner:Mark(n, done, msize)
        self.nm = self.nm + 1
        local mk = self.marks[self.nm]
        if not mk then
            mk = CreateFrame("Frame", nil, layerFrame)
            mk.glow = mk:CreateTexture(nil, "BACKGROUND"); mk.glow:SetTexture(MEDIA .. "circle")
            mk.glow:SetPoint("TOPLEFT", -3, 3); mk.glow:SetPoint("BOTTOMRIGHT", 3, -3); mk.glow:SetVertexColor(0, 0, 0, 0.45)
            mk.disc = mk:CreateTexture(nil, "BORDER"); mk.disc:SetTexture(MEDIA .. "circle"); mk.disc:SetAllPoints()
            mk.n = Num(mk, 12, P.ink); mk.n:SetPoint("CENTER", 0, 0); mk.n:SetShadowColor(0, 0, 0, 0)
            self.marks[self.nm] = mk
        end
        mk:SetFrameLevel(layerFrame:GetFrameLevel() + 2)
        mk:SetSize(msize, msize)
        local c = done and { 0.945, 0.851, 0.541 } or P.acc
        mk.disc:SetVertexColor(c[1], c[2], c[3], 1)
        mk.n:SetText(n)
        mk:Show()
        return mk
    end
    function owner:Finish()
        for i = self.nd + 1, #self.dots do self.dots[i]:Hide() end
        for i = self.nm + 1, #self.marks do self.marks[i]:Hide() end
        self.nd, self.nm = 0, 0
    end
end

-- OpenMap(이어 붙인 지도)이 보이는 중이면: 지도 m의 (x, y 0~1)가 세계 지도 그림판 위 어디인지 (0~1, 밖일 수도)
-- nil = OpenMap 아님(평소대로), false = 못 놓음
local function OMCanvas(m, x, y)
    local OM = _G.OpenMapAPI
    if not (OM and OM.major == 1 and (OM.version or 0) >= 2 and OM.IsStitched and OM.IsStitched()) then return end
    if not (m and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return false end
    local ok, cont, v = pcall(C_Map.GetWorldPosFromMapPos, m, CreateVector2D(x, y))
    if not (ok and cont and v) then return false end
    local ok2, cx, cy = pcall(OM.CanvasFromWorldPos, cont, v.x, v.y)
    if ok2 and cx then return cx, cy end
    return false
end

-- 세계 지도: 지도 그림판(캔버스) 위에 그려요
local wmLayer
-- 번호 원을 누르면: 그 자리의 블리자드 퀘스트 아이콘을 누른 것처럼 (퀘스트 범위가 떠요)
local function ClickBlizzQuest(id)
    local map = _G.WorldMapFrame
    id = tonumber(id)
    if not (map and id) then return false end
    if map.EnumerateAllPins then
        local ok, done = pcall(function()
            for pin in map:EnumerateAllPins() do
                local pid = pin.questID or (type(pin.questInfo) == "table" and pin.questInfo.questID)
                if pid == id and pin.IsShown and pin:IsShown() then
                    if pin.OnMouseClickAction and pcall(pin.OnMouseClickAction, pin, "LeftButton") then return true end
                    if pin.OnClick and pcall(pin.OnClick, pin, "LeftButton") then return true end
                    local f = pin.GetScript and (pin:GetScript("OnClick") or pin:GetScript("OnMouseUp"))
                    if f and pcall(f, pin, "LeftButton", true) then return true end
                end
            end
        end)
        if ok and done then return true end
    end
    -- 아이콘을 못 찾으면: 그 퀘를 고른 상태로만 (범위를 보여 주는 게임이면 같이 떠요)
    local hit = false
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then hit = pcall(C_SuperTrack.SetSuperTrackedQuestID, id) or hit end
    if map.SetFocusedQuestID then hit = pcall(map.SetFocusedQuestID, map, id) or hit end
    return hit
end
local function PaintWorldMap()
    local wm = _G.WorldMapFrame
    if not (wm and wm:IsShown() and wm.ScrollContainer and wm.ScrollContainer.Child and CDB) then return end
    local canvas = wm.ScrollContainer.Child
    if not wmLayer then
        wmLayer = CreateFrame("Frame", nil, canvas)
        wmLayer:SetAllPoints(canvas)
        DotPool(wmLayer, wmLayer, 7)
    end
    wmLayer:SetFrameLevel(math.min(canvas:GetFrameLevel() + 6000, 9000))   -- Questie 아이콘보다 위
    local m = wm.GetMapID and wm:GetMapID()
    local here = PlayerMap()
    local W, H = canvas:GetWidth(), canvas:GetHeight()
    -- OpenMap이 이어 붙인 지도를 보여 주는 중이면 옆 지역까지 이어서 그려요
    local stitched = OMCanvas(here, 0.5, 0.5) ~= nil
    if not (m and (m == here or stitched) and W and W > 0) then
        for _, bd in ipairs(wmLayer.badges or {}) do bd:Hide() end
        wmLayer:Finish(); return
    end
    -- 내 지역 지도(%) → 그림판 위 자리
    local function At(x, y)
        if stitched then
            local cx, cy = OMCanvas(here, x / 100, y / 100)
            if cx then return cx * 100, cy * 100 end
            return
        end
        return x, y
    end
    local pts = {}
    for _, p in ipairs(RoutePoints(here)) do
        if stitched then
            local cx, cy = At(p[1], p[2])
            if cx then pts[#pts + 1] = { cx, cy, p[3], p[4], p[5] } end
        elseif p[1] >= 0 and p[1] <= 100 and p[2] >= 0 and p[2] <= 100 then
            pts[#pts + 1] = p   -- 옆 지역 목표는 지도 위에 안 그려요
        end
    end
    local px, py = PlayerXY(here)
    if px then px, py = At(px, py) end
    local scale = math.max(0.5, W / 1002)
    if stitched then scale = 1 / math.max(0.05, canvas:GetScale() or 1) * 0.9 end   -- 확대해도 화면에서 같은 크기
    local line = {}
    if px then line[1] = { px, py } end
    for _, p in ipairs(pts) do line[#line + 1] = p end
    for i = 2, #line do
        local a, b = line[i - 1], line[i]
        local ax, ay, bx, by = a[1] / 100 * W, -a[2] / 100 * H, b[1] / 100 * W, -b[2] / 100 * H
        local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
        local step = 14 * scale
        local cnt = math.min(500, math.floor(len / step))
        for j = 1, cnt - 1 do
            local t = j / cnt
            local d = wmLayer:Dot(ax + (bx - ax) * t, ay + (by - ay) * t)
            d:SetSize(6 * scale, 6 * scale)
        end
    end
    -- 가까이 붙은 번호는 한 무리로 모아요
    local groups = {}
    for _, p in ipairs(pts) do
        local x, y = p[1] / 100 * W, -p[2] / 100 * H
        local g
        for _, q in ipairs(groups) do
            if math.abs(q.x - x) < 22 * scale and math.abs(q.y - y) < 22 * scale then g = q break end
        end
        if g then
            g.ns[#g.ns + 1] = p[3]; g.es[#g.es + 1] = p[5]; g.done = g.done and p[4]
        else
            groups[#groups + 1] = { x = x, y = y, ns = { p[3] }, es = { p[5] }, done = p[4] }
        end
    end
    -- 대표 번호 + 개수: 제일 앞 번호 원을 그 자리에, 겹치면 오른쪽 위에 "+N", 마우스를 올리면 묶인 퀘 목록
    wmLayer.badges = wmLayer.badges or {}
    local nb = 0
    local h = 20 * scale
    -- 지도를 덜 가리게: 다음 목표(첫 무리)만 번호 원, 나머지는 길 위 작은 점 (마우스 → 번호 + 퀘 이름)
    for gi, g in ipairs(groups) do
        local n = #g.ns
        local first = gi == 1
        -- 크기는 화면 기준 고정값, 지도 확대 비율은 프레임 SetScale로 (글자 크기가 0이 되지 않게)
        local mk = wmLayer:Mark(first and g.ns[1] or "", g.done, first and 23 or 9)
        mk:SetScale(scale)
        mk.n:SetFont(mk.n:GetFont(), first and 16 or 13, "")
        mk.disc:SetTexture(MEDIA .. "circle"); mk.glow:SetTexture(MEDIA .. "circle")
        if first then
            mk.glow:SetTexture(MEDIA .. "mring")                        -- 속이 비치게 얇은 테만
            mk.glow:SetVertexColor(1, 1, 1, 0.95)                       -- 흰 테
            mk.glow:SetPoint("TOPLEFT", -1, 1); mk.glow:SetPoint("BOTTOMRIGHT", 1, -1)
        else
            mk.glow:SetVertexColor(0.23, 0.11, 0.14, 0.9)               -- 진한 테
            mk.glow:SetPoint("TOPLEFT", -1.5, 1.5); mk.glow:SetPoint("BOTTOMRIGHT", 1.5, -1.5)
        end
        -- 다음 목표 원은 반투명 (속 40%) + 흰 번호, 마우스를 올리면 잠깐 꽉 찬 원
        mk.leelFirst = first
        local dc = g.done and { 0.945, 0.851, 0.541 } or P.acc
        mk.leelC = dc
        if first then
            mk.disc:SetVertexColor(dc[1], dc[2], dc[3], 0.4)
            mk.n:SetTextColor(1, 1, 1, 1)
            mk.n:SetShadowColor(0.23, 0.11, 0.14, 1); mk.n:SetShadowOffset(1, -1)
        else
            mk.n:SetShadowColor(0, 0, 0, 0)
        end
        mk:SetHitRectInsets(-6, -6, -6, -6)
        mk:SetFrameLevel(wmLayer:GetFrameLevel() + (first and 3 or 2))
        mk:ClearAllPoints(); mk:SetPoint("CENTER", wmLayer, "TOPLEFT", g.x / scale, g.y / scale)
        mk.leelG = g
        if not mk.leelHover then
            mk.leelHover = true
            mk:EnableMouse(true)
            mk:SetScript("OnEnter", function(self)
                if self.leelFirst and self.leelC then
                    local c = self.leelC
                    self.disc:SetVertexColor(c[1], c[2], c[3], 1)
                    self.n:SetTextColor(P.ink[1], P.ink[2], P.ink[3], 1); self.n:SetShadowColor(0, 0, 0, 0)
                end
                local gg = self.leelG
                if not gg then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                -- 레벨 · 진행 · 경험치 · 돈 · 보상 템 (문제가 생기면 예전처럼 이름만)
                if not pcall(PinTooltip, gg) then
                    ns.T.Set(GameTooltip, #gg.ns > 1 and ("이 자리 퀘 " .. #gg.ns .. "개") or "Leel Quest", 1, 0.84, 0.88)
                    for i, num in ipairs(gg.ns) do
                        local e = gg.es[i]
                        local t = e and e.title or "?"
                        if e and e.done then t = t .. " |cffffd34d(반납)|r" end
                        ns.T.Add(GameTooltip, ("|cfff2b3c2%d|r  %s"):format(num, t), 1, 1, 1)
                    end
                end
                ns.T.Add(GameTooltip, "|cff9a8a86Shift + 클릭 = 르엘 퀘스트에서 보기|r")
                GameTooltip:Show()
            end)
            mk:SetScript("OnMouseUp", function(self, btn)
                if btn ~= "LeftButton" then return end
                local gg = self.leelG
                local e = gg and gg.es and gg.es[1]
                if e and e.id and IsShiftKeyDown() and not IsAltKeyDown() and not IsControlKeyDown() then
                    -- Shift + 클릭: Leel Quest 판에서 그 퀘 펼쳐 보기 (지도는 닫아요)
                    local W = _G.WorldMapFrame
                    if W and W:IsShown() then if HideUIPanel then pcall(HideUIPanel, W) else W:Hide() end end
                    pcall(OpenQuestDetail, e)
                    return
                end
                if e and e.id then ClickBlizzQuest(e.id) end
            end)
            mk:SetScript("OnLeave", function(self)
                GameTooltip:Hide()
                if self.leelFirst and self.leelC then
                    local c = self.leelC
                    self.disc:SetVertexColor(c[1], c[2], c[3], 0.4)
                    self.n:SetTextColor(1, 1, 1, 1); self.n:SetShadowColor(0.23, 0.11, 0.14, 1)
                end
            end)
        end
        if n > 1 and first then
            nb = nb + 1
            local bd = wmLayer.badges[nb]
            if not bd then
                bd = CreateFrame("Frame", nil, wmLayer)
                bd.bg = bd:CreateTexture(nil, "BACKGROUND"); bd.bg:SetTexture(MEDIA .. "circle"); bd.bg:SetAllPoints()
                bd.bg:SetVertexColor(0.17, 0.12, 0.12, 1)
                bd.ring = bd:CreateTexture(nil, "BACKGROUND", nil, -1); bd.ring:SetTexture(MEDIA .. "circle")
                bd.ring:SetPoint("TOPLEFT", -1.5, 1.5); bd.ring:SetPoint("BOTTOMRIGHT", 1.5, -1.5)
                bd.ring:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
                bd.n = Num(bd, 10, P.accHi or P.acc); bd.n:SetPoint("CENTER", 0, 0); bd.n:SetShadowColor(0, 0, 0, 0)
                wmLayer.badges[nb] = bd
            end
            bd:SetScale(scale)
            bd:SetSize(15 + (n > 9 and 6 or 0), 15)
            bd.n:SetFont(bd.n:GetFont(), 10, "")
            bd.n:SetText("+" .. (n - 1))
            bd:SetFrameLevel(wmLayer:GetFrameLevel() + 4)
            bd:ClearAllPoints(); bd:SetPoint("CENTER", wmLayer, "TOPLEFT", g.x / scale + 20 * 0.55, g.y / scale + 20 * 0.55)
            bd:Show()
        end
    end
    for i = nb + 1, #wmLayer.badges do wmLayer.badges[i]:Hide() end
    wmLayer:Finish()
end

-- 추적창에서 누른 퀘: 지도에서 그 자리에 분홍 링이 8초 동안 콩콩
do
    local ring
    local function Focus()
        local W = _G.WorldMapFrame
        if not (W and W:IsShown() and W.ScrollContainer and W.ScrollContainer.Child) then return end
        local canvas = W.ScrollContainer.Child
        if not ring then
            ring = CreateFrame("Frame", nil, canvas)
            ring:SetSize(56, 56)
            ring.o = ring:CreateTexture(nil, "OVERLAY"); ring.o:SetTexture(MEDIA .. "mring"); ring.o:SetPoint("CENTER"); ring.o:SetSize(56, 56)
            ring.o:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
            ring.i = ring:CreateTexture(nil, "OVERLAY"); ring.i:SetTexture(MEDIA .. "circle")
            ring.i:SetPoint("CENTER"); ring.i:SetSize(14, 14); ring.i:SetVertexColor(1, 1, 1, 0.9)
            ring:SetScript("OnUpdate", function(self)
                local a = GetTime() - (self.t0 or 0)
                if a > 8 then self:Hide() return end
                local p = (a * 1.6) % 1
                local z = 56 * (0.6 + p * 0.9)
                self.o:ClearAllPoints(); self.o:SetPoint("CENTER"); self.o:SetSize(z, z); self.o:SetAlpha(1 - p)
            end)
        end
        local f = W.leelFocus
        local e = f and byId[f.id]
        if not e or GetTime() - f.t > 8 then ring:Hide() return end
        local m = W.GetMapID and W:GetMapID()
        local x, y = QuestPos(e, m)
        if x and OMCanvas(m, 0.5, 0.5) ~= nil then
            local cx, cy = OMCanvas(m, x / 100, y / 100)
            if cx then x, y = cx * 100, cy * 100 else x = nil end
        end
        if not x or x < 0 or x > 100 or y < 0 or y > 100 then ring:Hide() return end
        local s = canvas:GetScale() or 1
        ring:SetScale(1 / math.max(0.05, s))
        ring:SetFrameLevel(math.min(canvas:GetFrameLevel() + 6100, 9100))
        ring:ClearAllPoints()
        ring:SetPoint("CENTER", canvas, "TOPLEFT", x / 100 * canvas:GetWidth() * s, -y / 100 * canvas:GetHeight() * s)
        if not ring:IsShown() then ring.t0 = f.t; ring:Show() end
    end
    local orig = PaintWorldMap
    PaintWorldMap = function(...) orig(...); Focus() end
end

-- 미니맵: 내 위치 기준, 미니맵 확대 단계에 맞춰 야드 → 화면
local MM_OUT = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local MM_IN  = { [0] = 300, 240, 180, 120, 80, 50 }
local mmLayer
local function World(m, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local ok, _, v = pcall(C_Map.GetWorldPosFromMapPos, m, CreateVector2D(x / 100, y / 100))
    if ok and v then return v.x, v.y end     -- x = 북, y = 서
end
local function PaintMinimap()
    local mm = _G.Minimap
    if not (mm and CDB) then return end
    if not mmLayer then
        mmLayer = CreateFrame("Frame", nil, mm)
        mmLayer:SetAllPoints(mm)
        DotPool(mmLayer, mmLayer, 4)
    end
    mmLayer:SetFrameLevel(mm:GetFrameLevel() + 5)
    local m = PlayerMap()
    local px, py = PlayerXY(m)
    local route = Route()
    if not (px and (#route > 0 or ns.LQPrepOn())) then mmLayer:Finish(); return end
    local pn, pw = World(m, px, py)
    if not pn then mmLayer:Finish(); return end
    local zoom = mm:GetZoom() or 0
    local indoor = IsIndoors and IsIndoors()
    local diam = (indoor and MM_IN or MM_OUT)[zoom] or 300
    local R = mm:GetWidth() / 2
    local k = R * 2 / diam                       -- 야드 → 화면
    local rot = GetCVar and GetCVar("rotateMinimap") == "1"
    local f = rot and GetPlayerFacing and GetPlayerFacing() or 0
    local cs, sn = math.cos(f), math.sin(f)
    local function ToScreen(n, w)
        local east, north = -(w - pw), (n - pn)
        if rot then east, north = east * cs + north * sn, -east * sn + north * cs end
        return east * k, north * k
    end
    local line = { { pn, pw } }
    for _, p in ipairs(RoutePoints(m)) do
        local n, w = World(m, p[1], p[2])
        if n then line[#line + 1] = { n, w, p[3], p[4] } end
    end
    local limit = R - 6
    for i = 2, #line do
        local a, b = line[i - 1], line[i]
        local ax, ay = ToScreen(a[1], a[2])
        local bx, by = ToScreen(b[1], b[2])
        local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
        local cnt = math.floor(len / 8)
        for j = 1, cnt - 1 do
            local t = j / cnt
            local x, y = ax + (bx - ax) * t, ay + (by - ay) * t
            if x * x + y * y < limit * limit then
                mmLayer:Dot(x, y, "CENTER")
            end
        end
        if bx * bx + by * by < (R - 10) ^ 2 then
            local mk = mmLayer:Mark(b[3], b[4], 16)
            mk.n:SetFont(mk.n:GetFont(), 10, "")
            mk:ClearAllPoints(); mk:SetPoint("CENTER", mmLayer, "CENTER", bx, by)
        end
    end
    mmLayer:Finish()
end

local lineTicker = CreateFrame("Frame")
local lineAcc = 0
lineTicker:SetScript("OnUpdate", function(_, el)
    lineAcc = lineAcc + el
    if lineAcc < 0.15 then return end
    lineAcc = 0
    if not CDB then return end
    local active = ((CDB.route and #CDB.route > 0) or ns.LQPrepOn()) and DB.mapLines ~= false
    if active then
        PaintMinimap()
        if _G.WorldMapFrame and _G.WorldMapFrame:IsShown() then PaintWorldMap() end
    else
        if mmLayer then mmLayer:Finish() end
        if wmLayer then wmLayer:Finish() end
    end
end)

----------------------------------------------------------------------
-- 알림 (새 지역 · 새 퀘)
----------------------------------------------------------------------
local toast
Toast = function(title, text, btnLabel, fn, short1, short2)
    local t0 = _G.ForgLevelingFrame
    if trk and trk.band and t0 and t0:IsShown() then
        local b = trk.band
        b.full1, b.full2 = title, text
        b.t:SetText(short1 or title); b.s:SetText(short2 or text)
        b.b:SetLabel(btnLabel)
        b.b:SetScript("OnClick", function() b:Hide(); fn(); RefreshTracker() end)
        b.left = 8; b.hover = false
        b:Show()
        RefreshTracker()
        return
    end
    if not toast then
        toast = CreateFrame("Frame", nil, UIParent)
        toast:SetSize(380, 62); toast:SetFrameStrata("HIGH")
        Plate(toast, 18, { 0.114, 0.082, 0.078, 0.96 }, { P.acc[1], P.acc[2], P.acc[3], 0.9 })
        local bun = CreateFrame("Frame", nil, toast); bun:SetSize(30, 30); bun:SetPoint("LEFT", 14, 0)
        local bd = bun:CreateTexture(nil, "ARTWORK"); bd:SetTexture(MEDIA .. "circle"); bd:SetAllPoints(); bd:SetVertexColor(P.acc[1], P.acc[2], P.acc[3], 1)
        local bi = bun:CreateTexture(nil, "OVERLAY"); bi:SetTexture(MEDIA .. "bunny"); bi:SetAllPoints()
        toast.t = Font(toast, 15, P.tx); toast.t:SetPoint("TOPLEFT", 54, -12); toast.t:SetPoint("RIGHT", -120, 0); toast.t:SetJustifyH("LEFT"); toast.t:SetWordWrap(false)
        toast.s = Font(toast, 11.5, DIM); toast.s:SetPoint("TOPLEFT", toast.t, "BOTTOMLEFT", 0, -4); toast.s:SetPoint("RIGHT", -120, 0); toast.s:SetJustifyH("LEFT"); toast.s:SetWordWrap(false)
        local x = CreateFrame("Button", nil, toast); x:SetSize(22, 22); x:SetPoint("RIGHT", -12, 0)
        RR(x, 7, CHIP, "BACKGROUND", 0, 0)
        local xt = x:CreateTexture(nil, "ARTWORK"); xt:SetTexture(MEDIA .. "hb_x"); xt:SetSize(12, 12); xt:SetPoint("CENTER")
        xt:SetVertexColor(P.tx2[1], P.tx2[2], P.tx2[3], 1)
        x:SetScript("OnClick", function() toast:Hide() end)
        toast.b = Button(toast, "고르기", true, function() end, 60)
        toast.b:SetPoint("RIGHT", x, "LEFT", -8, 0)
        toast:SetScript("OnUpdate", function(self, el)
            self.left = (self.left or 0) - el
            if self.left <= 0 then self:Hide() end
        end)
    end
    toast.t:SetText(title); toast.s:SetText(text)
    toast.b:SetLabel(btnLabel)
    toast.b:SetScript("OnClick", function() toast:Hide(); fn() end)
    -- 자리: 게임 퀘스트 메시지(화면 위 가운데)와 안 겹치게 Leel Quest 창 왼쪽 옆, 창이 없으면 화면 가운데 조금 위
    toast:ClearAllPoints()
    toast:SetClampedToScreen(true)
    local t = _G.ForgLevelingFrame
    if t and t:IsShown() and t:GetLeft() then
        toast:SetPoint("TOPRIGHT", t, "TOPLEFT", -12, 0)
    else
        toast:SetPoint("CENTER", UIParent, "CENTER", 0, 180)
    end
    toast.left = 15
    toast:Show()
end

local seenZone = {}
local function ZoneToast()
    if DB.zoneToast == false or InCombatLockdown() then return end
    local m = PlayerMap()
    local zone = MapName(m) or ZoneText()
    if not zone or zone == "" or seenZone[zone] then return end
    if IsInInstance and IsInInstance() then return end
    local here, done = 0, 0
    for _, e in ipairs(log) do
        if e.done then local x, y = QuestPos(e, m); if x and x >= 0 and x <= 100 and y >= 0 and y <= 100 then done = done + 1 end
        elseif InZone(e, m) then here = here + 1 end
    end
    if here + done == 0 then return end
    seenZone[zone] = true
    if Voice then Voice("zone") end
    Toast(zone .. " 도착!", ns.T("받아 둔 퀘 중 여기서 할 것 %d개 · 완료 %d개"):format(here, done), "고르기", function()
        MakeBoard(); board:Show(); AutoRoute()
    end, zone, ns.T("할 것 %d · 완료 %d"):format(here, done))
end

-- 새 퀘를 받으면 (B안): 혼자 하기 좋은 퀘는 알아서 길에 넣고, 위험한 퀘만 물어봐요
--   위험: 정예 · 던전 · 공격대 · 파티 퀘, 내 레벨보다 3 이상 높은 퀘, 다른 대륙 퀘
--   물어본 퀘를 안 넣으면 "보류"로 남아요 (퀘판에서 넣을 수 있어요)
local function RiskOf(e)
    if e.tag then return TAG_NAME[e.tag] or "정예" end
    if e.group and e.group > 1 then return "파티" end
    local me = UnitLevel("player") or 1
    if (e.level or 0) >= me + 3 then return "레벨 " .. e.level end
    local z = ZoneIdByName(ZoneKey(e))
    local here = PlayerMap()
    if z and here then
        local c1, c2 = ContinentOf(z), ContinentOf(here)
        if c1 and c2 and c1 ~= c2 then return "다른 대륙" end
    end
end
-- 토끼 추천 순서가 있으면 새 퀘를 그 순서 안의 가장 덜 돌아가는 자리에 끼워요
--   (그냥 두면 추천 밖 퀘로 맨 뒤에 붙어서, 바로 옆 퀘가 반납들 뒤로 밀렸어요)
local function InsertIntoRec(id, retry)
    local rec = CDB.rec
    if not (rec and rec.order) then return end
    for i, rid in ipairs(rec.order) do
        if rid == id then
            if not retry then return end
            table.remove(rec.order, i)       -- 다시 넣기 (처음엔 위치를 몰라서 맨 뒤에 붙였던 것)
            break
        end
    end
    local m = PlayerMap()
    local e = byId[id]
    local nx, ny
    if e then nx, ny = QuestPos(e, m) end      -- ("e and QuestPos()"는 값 하나만 돌려줘서 y가 빠졌어요)
    if not (nx and ny) then
        table.insert(rec.order, id)
        -- 막 받은 퀘는 Questie 아이콘이 늦게 생겨 위치를 모를 때가 있어요: 3초 뒤 한 번 더 자리 잡기
        if not retry then
            C_Timer.After(3, function()
                if not (byId[id] and Sel()[id] and CDB.rec) then return end
                InsertIntoRec(id, true)
                CDB.route = BuildOrder()
                if RefreshTracker then RefreshTracker() end
                if RefreshBoard then RefreshBoard() end
            end)
        end
        return
    end
    -- 토끼 추천과 같은 기준: 거리(야드) + 레벨 1 차이 = 300m
    --   낮은 레벨 퀘가 높은 레벨 묶음 뒤로, 높은 레벨 퀘가 낮은 레벨 묶음 앞으로 가지 않게
    local function dist(a, b)
        local yd = Yards(m, a[1], a[2], b[1], b[2])
        return yd or (math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) * 15)
    end
    local function lv(x) return (x and not x.done and x.level) or nil end
    local newLv = lv(e)
    local px, py = PlayerXY(m)
    local pts = { { px or nx, py or ny } }          -- 1번 = 내 자리
    local idx = { 0 }
    local lvs = { false }
    for i, rid in ipairs(rec.order) do
        local re = byId[rid]
        local x, y
        if re then x, y = QuestPos(re, m) end
        if x and y then pts[#pts + 1] = { x, y }; idx[#idx + 1] = i; lvs[#lvs + 1] = lv(re) or false end
    end
    local p = { nx, ny }
    local bestAt, bestCost = #rec.order + 1, math.huge
    for k = 1, #pts do
        local a, b = pts[k], pts[k + 1]
        local cost = b and (dist(a, p) + dist(p, b) - dist(a, b)) or dist(a, p)
        if newLv then
            -- 앞에 있는 할 일 중 나보다 레벨 높은 것, 뒤에 있는 할 일 중 나보다 레벨 낮은 것만큼 벌점
            for j = 2, #pts do
                local L = lvs[j]
                if L then
                    if j <= k and L > newLv then cost = cost + (L - newLv) * 300 end
                    if j > k and L < newLv then cost = cost + (newLv - L) * 300 end
                end
            end
        end
        if cost < bestCost then
            bestCost = cost
            bestAt = b and idx[k + 1] or (#rec.order + 1)
        end
    end
    table.insert(rec.order, bestAt, id)
end

local function AddToRoute(id)
    InsertIntoRec(id)
    Sel()[id] = true
    CDB.route = BuildOrder()
    CDB.total = (CDB.total or 0) + 1
    if CDB.held then CDB.held[id] = nil end
    newAt[id] = GetTime()
    C_Timer.After(61, function() if RefreshTracker then RefreshTracker() end end)
end
local function NewQuestToast(id)
    if not (id and CDB.route and #CDB.route > 0) then return end
    local e = byId[id]
    if not e or Sel()[id] then return end
    local risk = RiskOf(e)
    if not risk then
        AddToRoute(id)
        local pos = 0
        for i, rid in ipairs(CDB.route) do if rid == id then pos = i break end end
        Toast("+ 길에 넣었어요", e.title .. (pos > 0 and (" · " .. pos .. "번 자리") or ""), "빼기", function()
            Sel()[id] = nil
            CDB.route = BuildOrder()
            CDB.total = math.max(0, (CDB.total or 1) - 1)
            newAt[id] = nil
            RefreshTracker(); RefreshBoard()
        end, "+ 길에 넣었어요", e.title)
        if trk and trk.band and trk.band:IsShown() then trk.band.left = 5 end
        RefreshTracker(); RefreshBoard()
        return
    end
    -- 위험한 퀘: 물어봐요 (안 누르면 보류)
    CDB.held = CDB.held or {}
    CDB.held[id] = true
    AskSound()
    Toast(risk .. " · " .. e.title, "혼자 하기 어려울 수 있어요. 길에 넣을까요?", "넣기", function()
        AddToRoute(id)
        RefreshTracker(); RefreshBoard()
    end, risk .. " · " .. e.title, "넣을까요? 안 넣으면 보류로 남아요")
end

----------------------------------------------------------------------
-- 이벤트
----------------------------------------------------------------------
local pendingRefresh = false
local function SoonRefresh()
    if pendingRefresh then return end
    pendingRefresh = true
    C_Timer.After(0.3, function()
        pendingRefresh = false
        ReadLog(); Learn()
        CheckGoals()
        -- 로그에서 사라진 퀘(반납 · 포기)는 고른 목록에서도 빼요
        for id in pairs(Sel()) do if not byId[id] then Sel()[id] = nil end end
        -- 길 밖 퀘가 완료되면 반납을 길에 넣어요 (C안)
        CDB.doneAll = CDB.doneAll or {}
        local added = {}
        local following = CDB.route and #CDB.route > 0
        for _, e in ipairs(log) do
            if e.id and not e.failed then
                local was = CDB.doneAll[e.id]
                if following and DB.autoTurnin ~= false and e.done and was == false and not Sel()[e.id] then
                    added[#added + 1] = e
                end
                CDB.doneAll[e.id] = e.done and true or false
            end
        end
        for id in pairs(CDB.doneAll) do if not byId[id] then CDB.doneAll[id] = nil end end
        if #added > 0 then
            for _, e in ipairs(added) do AddToRoute(e.id) end
            local e1 = added[1]
            Toast("+ 반납 넣었어요", e1.title .. (#added > 1 and (" 외 " .. (#added - 1) .. "개") or ""), "빼기", function()
                for _, e in ipairs(added) do Sel()[e.id] = nil; newAt[e.id] = nil end
                CDB.route = BuildOrder()
                CDB.total = math.max(0, (CDB.total or #added) - #added)
                RefreshTracker(); RefreshBoard()
            end, "+ 반납 넣었어요", e1.title)
            if trk and trk.band and trk.band:IsShown() then trk.band.left = 5 end
        end
        -- 퀘를 다 하면(보고할 곳이 생기면) 길을 다시 짜요: 할 일 먼저, 보고는 끝에
        CDB.doneSeen = CDB.doneSeen or {}
        local changed = false
        for id in pairs(Sel()) do
            local e = byId[id]
            local d = e and e.done or false
            if CDB.doneSeen[id] ~= d then
                if CDB.doneSeen[id] ~= nil then changed = true end
                CDB.doneSeen[id] = d
            end
        end
        if changed and CDB.route and #CDB.route > 0 then CDB.route = BuildOrder() end
        RefreshTracker(); RefreshBoard()
    end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("QUEST_LOG_UPDATE")
ev:RegisterEvent("QUEST_ACCEPTED")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("QUEST_PROGRESS")
ev:RegisterEvent("QUEST_COMPLETE")
ev:RegisterEvent("QUEST_TURNED_IN")
ev:RegisterEvent("QUEST_REMOVED")
ev:SetScript("OnEvent", function(_, e, a1, a2)
    if e == "PLAYER_LOGIN" then
        ForgLevelingDB = ForgLevelingDB or {}
        ForgLevelingCharDB = ForgLevelingCharDB or {}
        DB, CDB = ForgLevelingDB, ForgLevelingCharDB
        MakeTracker()
        ReadLog(); Learn()
        CheckGoals()      -- 처음엔 지금 상태만 기억 (소리 안 남)
        RefreshTracker()
        C_Timer.After(6, function() ReadLog(); ZoneToast(); if not (CDB.route and #CDB.route > 0) then AutoRoute() end end)
        return
    end
    if not DB then return end
    if e == "QUEST_PROGRESS" or e == "QUEST_COMPLETE" then
        -- 반납 창: Questie의 영어 NPC 이름 → 게임의 한글 이름을 배워요
        local okQ, id = pcall(GetQuestID)
        local q = okQ and byId[id]
        local okN, ko = pcall(UnitName, "npc")
        if q and okN and type(ko) == "string" and not (issecretvalue and issecretvalue(ko)) and ko ~= "" then
            QuestiePos(q, PlayerMap(), nil, nil)
            local c = qieCache[q.id]
            for _, pt in ipairs(c and c.fin or {}) do
                if type(pt.npc) == "string" and pt.npc ~= ko and not pt.npc:find("[\128-\255]") then
                    DB.npcKo = DB.npcKo or {}
                    DB.npcKo[pt.npc] = ko
                end
            end
        end
        return
    end
    if e == "QUEST_ACCEPTED" then
        local id = a2 or a1
        if type(id) == "number" and id < 100 and a2 == nil then id = nil end
        C_Timer.After(0.5, function() ReadLog(); NewQuestToast(id); RefreshTracker(); RefreshBoard(); AutoRoute() end)
    elseif e == "ZONE_CHANGED_NEW_AREA" then
        C_Timer.After(2, function() ReadLog(); ZoneToast(); RefreshTracker(); RefreshBoard(); AutoRoute() end)
    elseif e == "QUEST_TURNED_IN" or e == "QUEST_REMOVED" or e == "PLAYER_LEVEL_UP" then
        SoonRefresh()
        C_Timer.After(0.8, AutoRoute)
    else
        SoonRefresh()
        if ns.PQ then ns.PQ.at = 0; ns.PQ.SoonSend() end
    end
end)

----------------------------------------------------------------------
-- 명령어 (허브 "고르기 판 열기"도 이걸 불러요)
----------------------------------------------------------------------
SLASH_FORGLEVELING1 = "/forg"
SLASH_FORGLEVELING2 = "/길잡이"
SLASH_FORGLEVELING3 = "/퀘판"
SlashCmdList.FORGLEVELING = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if not DB then return end
    if msg == "따라" or msg == "창" or msg == "track" then
        if trk then trk:SetShown(not trk:IsShown()) end
    elseif msg:find("^소리") or msg:find("^sound") then
        local a = msg:gsub("^소리%s*", ""):gsub("^sound%s*", "")
        if a == "끔" or a == "끄기" or a == "off" then
            DB.sndOff = true; Print("퀘스트 소리 끔")
        elseif a == "켬" or a == "켜기" or a == "on" then
            DB.sndOff = nil; DoneSound(); Print("퀘스트 소리 켬")
        else
            Print("퀘스트 소리: " .. (DB.sndOff and "끔" or "켬") .. "  ·  /퀘판 소리 켬 · 끔")
            if not DB.sndOff then DoneSound() end
        end
    elseif msg == "목표" then
        local e = Route()[1] or log[1]
        if e then Goal(e.id, false, "시험 목표 1/1") end
    elseif msg == "도장" or msg == "stamp" then
        -- 시험: 맨 위 퀘에 완료 도장을 찍어 봐요
        local e = Route()[1] or log[1]
        if e then Goal(e.id, true) end
    elseif msg:find("^효과") or msg:find("^fx") then
        local a = msg:gsub("^효과%s*", ""):gsub("^fx%s*", "")
        if a == "끔" or a == "끄기" or a == "off" then DB.fxOff = true elseif a == "켬" or a == "켜기" or a == "on" then DB.fxOff = nil end
        Print("완료 도장 효과: " .. (DB.fxOff and "끔" or "켬") .. "  ·  /퀘판 효과 켬 · 끔  ·  /퀘판 도장 (시험)")
    elseif msg == "알림" or msg == "toast" then
        DB.zoneToast = DB.zoneToast == false
        Print("지역 알림 " .. (DB.zoneToast ~= false and "켬" or "끔"))
    elseif msg == "점검" then
        local m = PlayerMap(); local px, py = PlayerXY(m)
        local e = Route()[1]
        Print(ns.T("지도 %s · 내 위치 %s"):format(tostring(m), px and ("%.1f, %.1f"):format(px, py) or "모름"))
        if e then
            local x, y, src = QuestPos(e, m)
            Print(ns.T("첫 퀘 %s · 위치 %s (%s)"):format(e.title, x and ("%.1f, %.1f"):format(x, y) or "모름", SRC[src]))
            if px and x then
                local yd, dx, dy = Yards(m, px, py, x, y)
                Print(ns.T("거리 %s야드 · 북 %s · 서 %s"):format(tostring(yd and math.floor(yd)), tostring(dx and math.floor(dx)), tostring(dy and math.floor(dy))))
            end
        end
    elseif msg == "초기화" then
        DB.trkPos, DB.boardPos, DB.trkW, DB.trkH = nil, nil, nil, nil
        if trk then trk:ClearAllPoints(); trk:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -280) end
        if board then board:ClearAllPoints(); board:SetPoint("CENTER", 0, 30) end
        Print("창 자리를 처음대로.")
    else
        ToggleBoard()
    end
end

ns.ToggleBoard = ToggleBoard
ns.RabbitRec = FillGuide
_G.LeelQuestBoard_Toggle = ToggleBoard
-- 허브: 창 크기 (왼쪽 위 모서리는 그 자리에 그대로)
_G.LeelQuestSetScale = function(v)
    if not DB then return end
    DB.trkScale = v
    if trk then
        if trk:GetLeft() then trk.SavePos() end
        trk:SetScale(v)
        if DB.trkPos then trk:ClearAllPoints(); trk:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", DB.trkPos[3] / v, DB.trkPos[4] / v) end
    end
end
_G.LeelQuestRefresh = function() if trk and RefreshTracker then pcall(RefreshTracker) end end
_G.LeelQuestTrackerShown = function() return trk and trk:IsShown() and true or false end
-- 큰 지도(Leel Map)가 따라가는 길을 그릴 때 씀: 내 지역 지도 번호와 길 점들 (0~1, 옆 지역은 범위 밖 값)
_G.LeelQuestRoute = function()
    if not (CDB and CDB.route and #CDB.route > 0 and DB.mapLines ~= false) then return end
    local m = PlayerMap()
    if not m then return end
    local out = {}
    for _, p in ipairs(RoutePoints(m)) do
        out[#out + 1] = { x = p[1] / 100, y = p[2] / 100, n = p[3], done = p[4], title = p[5] and p[5].title }
    end
    return m, out
end


----------------------------------------------------------------------
-- Questie 지도 아이콘(느낌표 · 물음표) 툴팁에 경험치 · 레벨 · 돈 · 보상 템 덧붙이기
----------------------------------------------------------------------
;(function()
    local function Comma2(n) return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end
    local function LvCol(lv)
        local col = lv and lv > 0 and GetQuestDifficultyColor and GetQuestDifficultyColor(lv)
        return col and ("|cff%02x%02x%02x"):format(col.r * 255, col.g * 255, col.b * 255) or "|cffffffff"
    end
    local function LogRewards(id)
        local idx = GetQuestLogIndexByID and GetQuestLogIndexByID(id)
        if not idx or idx == 0 or not SelectQuestLogEntry then return end
        local out = { items = {}, choices = {} }
        local sel = GetQuestLogSelection and GetQuestLogSelection()
        pcall(function()
            SelectQuestLogEntry(idx)
            for i = 1, (GetNumQuestLogRewards and GetNumQuestLogRewards() or 0) do
                local _, tex = GetQuestLogRewardInfo(i); if tex then out.items[#out.items + 1] = tex end
            end
            for i = 1, (GetNumQuestLogChoices and GetNumQuestLogChoices() or 0) do
                local _, tex = GetQuestLogChoiceInfo(i); if tex then out.choices[#out.choices + 1] = tex end
            end
        end)
        if sel then pcall(SelectQuestLogEntry, sel) end
        return out
    end
    local dbg = false
    local function D(...) if dbg then print("|cfff2b3c2[퀘핀]|r", ...) end end
    local function AddInfo(icon, tip)
        D("부름", tip == GameTooltip, icon and icon.data and tostring(icon.data.Id), icon and icon.data and tostring(icon.data.Type), tip.leelQAdded)
        if tip ~= GameTooltip or not QuestieLoader then return end
        if tip.leelQAdded then return end
        tip.leelQAdded = true
        local DB = QuestieLoader:ImportModule("QuestieDB")
        local XP = QuestieLoader:ImportModule("QuestXP")
        if not DB or not DB.QueryQuestSingle then return end
        local ids, seen = {}, {}
        local function add(d)
            local id = d and d.Id
            if type(id) == "number" and not seen[id] and #ids < 5 then seen[id] = true; ids[#ids + 1] = id end
        end
        add(icon and icon.data)
        for _, ic in ipairs(tip._showIcons or {}) do add(ic.data) end
        D("퀘 개수", #ids)
        if #ids == 0 then return end
        ns.T.Add(tip, " ")
        for _, id in ipairs(ids) do
            local ok, lv = pcall(DB.QueryQuestSingle, id, "questLevel")
            local _, req = pcall(DB.QueryQuestSingle, id, "requiredLevel")
            local _, name = pcall(DB.QueryQuestSingle, id, "name")
            lv = ok and tonumber(lv) or nil
            local xp = 0
            if XP and XP.GetQuestLogRewardXP then local okX, v = pcall(XP.GetQuestLogRewardXP, XP, id); if okX then xp = tonumber(v) or 0 end end
            local money = 0
            if XP and XP.GetQuestRewardMoney then local okM, v = pcall(XP.GetQuestRewardMoney, id); if okM then money = tonumber(v) or 0 end end
            if #ids > 1 and type(name) == "string" then ns.T.Add(tip, LvCol(lv) .. "[" .. (lv or "?") .. "]|r " .. name, 1, 1, 1) end
            local left = (xp > 0) and ("경험치 |cffffd6e0+" .. Comma2(xp) .. "|r") or "경험치 |cff9a8a86?|r"
            local right = (money > 0 and GetCoinTextureString) and GetCoinTextureString(money) or ""
            tip:AddDoubleLine(left, right, 0.95, 0.88, 0.86, 1, 1, 1)
            local info = (lv and (LvCol(lv) .. "퀘 레벨 " .. lv .. "|r") or "")
            local myLv = UnitLevel("player") or 0
            req = tonumber(req)
            if req and req > 0 then
                info = info .. (info ~= "" and "  ·  " or "") .. ((myLv < req) and ("|cffff7a7a" .. req .. "레벨부터|r") or ("|cff9a8a86받을 수 있음 " .. req .. "+|r"))
            end
            if info ~= "" then ns.T.Add(tip, info) end
            local rw = LogRewards(id)
            if rw and (#rw.items > 0 or #rw.choices > 0) then
                local s = ""
                for _, tx in ipairs(rw.items) do s = s .. "|T" .. tx .. ":20:20:0:0|t " end
                if #rw.choices > 0 then
                    for _, tx in ipairs(rw.choices) do s = s .. "|T" .. tx .. ":20:20:0:0|t " end
                    s = s .. " |cff9a8a86중 1개 고르기|r"
                end
                ns.T.Add(tip, s)
            end
        end
        local inLog = false
        for _, id in ipairs(ids) do if byId and byId[id] then inLog = true end end
        if inLog then ns.T.Add(tip, "|cff9a8a86Shift + 클릭 = 르엘 퀘스트에서 보기|r") end
        tip:Show()
    end
    local busy = false   -- 우리가 붙이고 다시 Show 하는 동안 또 불리면 무한 반복 (C stack overflow) → 막기
    local hooked
    local function TryHook()
        if hooked or not QuestieLoader then return end
        local ok, M = pcall(QuestieLoader.ImportModule, QuestieLoader, "MapIconTooltip")
        if ok and M and M.ShowOnTooltip then
            hooked = true
            hooksecurefunc(M, "ShowOnTooltip", function(icon, tip)
                if busy then return end
                busy = true
                local ok, err = pcall(AddInfo, icon, tip)
                busy = false
                if not ok then D("오류", err) end
            end)
        end
    end
    -- 다른 길로 그려도 꼭 붙게: Questie가 툴팁을 띄운 뒤(ShownAsMapIcon) 한 번
    GameTooltip:HookScript("OnTooltipCleared", function(self) self.leelQAdded = nil end)
    GameTooltip:HookScript("OnHide", function(self) self.leelQAdded = nil end)
    -- 지도 위 퀘스트 아이콘이 어느 애드온 것이든 (Questie · OpenMap · 게임 기본 핀): 툴팁 주인에게서 퀘 번호 찾기
    local function OnMap(f)
        local n = 0
        while f and n < 12 do
            if f == WorldMapFrame or f == _G.OpenMapFrame then return true end
            local nm = f.GetName and f:GetName()
            if nm and (nm:find("^WorldMap") or nm:find("^OpenMap") or nm:find("^Questie") or nm:find("^LeelMap")) then return true end
            f = f.GetParent and f:GetParent(); n = n + 1
        end
    end
    local function QuestIdOf(own)
        if not own then return end
        local d = own.data
        local id = own.questID or own.questId or (type(d) == "table" and (d.Id or d.id or d.questID))
        if not id and own.GetQuestID then local ok, v = pcall(own.GetQuestID, own); if ok then id = v end end
        return tonumber(id)
    end
    hooksecurefunc(GameTooltip, "Show", function(self)
        if busy or self.leelQAdded then return end
        local own = self:GetOwner()
        local id
        if self.ShownAsMapIcon and self._showData and (own == self._owner or own == self._showOwner) then
            id = self._showData.Id
        elseif own and OnMap(own) then
            id = QuestIdOf(own)
        end
        if dbg then D("툴팁", own and (own.GetName and own:GetName() or "이름없음") or "주인없음", "퀘", tostring(id), "지도", tostring(own and OnMap(own))) end
        if not id then return end
        busy = true
        local ok, err = pcall(AddInfo, { data = { Id = id } }, self)
        busy = false
        if not ok then D("오류", err) end
    end)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_LOGIN")
    ev:SetScript("OnEvent", function() TryHook(); C_Timer.After(3, TryHook) end)
    ------------------------------------------------------------------
    -- Shift + 클릭 = 퀘 자세히 보기 (Questie 지도 아이콘)
    --   받은 퀘 → 게임 퀘스트 일지를 그 퀘로 · 아직 안 받은 퀘 → 르엘 자세히 창
    --   Questie 원래 기능(숨기기)은 Shift + Alt + 클릭
    ------------------------------------------------------------------
    -- 받은 퀘만: Leel Quest 판을 열고 그 퀘를 펼쳐서 (추적창 Shift+클릭과 같게) · 안 받은 퀘는 아무것도 안 해요
    local function ShowQuest(id)
        local e = byId and byId[id]
        if not e then for _, x in ipairs(log or {}) do if x.id == id then e = x break end end end
        if not e then return end
        local W = _G.WorldMapFrame
        if W and W:IsShown() then if HideUIPanel then pcall(HideUIPanel, W) else W:Hide() end end
        OpenQuestDetail(e)
    end
    local shiftAt, nWrapped = 0, 0
    local function IdFrom(fr)
        local n = 0
        while fr and n < 4 do
            local d = fr.data
            if type(d) == "table" and type(d.Id) == "number" and (d.QuestData or d.Type == "available" or d.Type == "complete") then return d.Id end
            local q = QuestIdOf(fr)
            if q and q > 0 then return q end
            fr = fr.GetParent and fr:GetParent(); n = n + 1
        end
    end
    local function ShiftOK()
        return IsShiftKeyDown() and not IsAltKeyDown() and not IsControlKeyDown()
            and not (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow())
    end
    -- 지금 마우스 아래(또는 떠 있는 지도 툴팁)의 받은 퀘 번호 (여러 퀘가 겹치면 받은 퀘 먼저)
    local function HoverQuest()
        local cand = {}
        local foci = GetMouseFoci and GetMouseFoci()
        local fr = (type(foci) == "table" and foci[1]) or (GetMouseFocus and GetMouseFocus())
        if fr and OnMap(fr) then local id = IdFrom(fr); if id then cand[#cand + 1] = id end end
        local tt = GameTooltip
        if tt and tt:IsShown() then
            local own = tt:GetOwner()
            if own and OnMap(own) then local id = IdFrom(own); if id then cand[#cand + 1] = id end end
            if tt.ShownAsMapIcon and tt._showData and type(tt._showData.Id) == "number" then cand[#cand + 1] = tt._showData.Id end
            for _, ic in ipairs(tt.ShownAsMapIcon and tt._showIcons or {}) do
                if type(ic) == "table" and type(ic.data) == "table" and type(ic.data.Id) == "number" then cand[#cand + 1] = ic.data.Id end
            end
        end
        for _, id in ipairs(cand) do if byId and byId[id] then return id, fr end end
        return cand[1], fr
    end
    local function Go(why)
        local id, fr = HoverQuest()
        D(why, fr and fr.GetName and fr:GetName() or "?", tostring(id), tostring(id and byId and byId[id] and true))
        if not id then return end
        shiftAt = GetTime()
        local ok, err = pcall(ShowQuest, id)
        if not ok then D("오류", err) end
    end
    -- Shift + 클릭 (누르는 순간 · 아이콘 클릭 둘 다에서 잡아요)
    local gm = CreateFrame("Frame")
    pcall(gm.RegisterEvent, gm, "GLOBAL_MOUSE_DOWN")
    gm:SetScript("OnEvent", function(_, _, a1)
        if a1 ~= "LeftButton" or not ShiftOK() then return end
        if GetTime() - shiftAt < 1 then return end
        Go("Shift 클릭")
    end)
    -- Questie '숨기기' 확인 창은 방금 자세히 보기를 열었으면 안 띄워요
    local popHooked
    local function HookPopup()
        if popHooked or not QuestieLoader then return end
        local ok, Pop = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestiePopup")
        if not ok or type(Pop) ~= "table" or type(Pop.Show) ~= "function" then return end
        popHooked = true
        local orig = Pop.Show
        Pop.Show = function(name, ...)
            if name == "QUESTIE_CONFIRMHIDE" and GetTime() - shiftAt < 1 then return end
            return orig(name, ...)
        end
    end
    -- 2) Questie 아이콘 클릭 (위에서 못 잡았을 때)
    local function Wrap(fr)
        if not fr or fr.leelShift or not fr.GetScript then return end
        local orig = fr:GetScript("OnClick")
        if not orig then return end
        fr.leelShift = true
        nWrapped = nWrapped + 1
        fr:SetScript("OnClick", function(self, btn, ...)
            if btn == "LeftButton" and ShiftOK() then
                if GetTime() - shiftAt < 1 then return end   -- 누를 때 이미 열었어요
                local id = IdFrom(self)
                D("Shift 클릭", tostring(id))
                if id then
                    shiftAt = GetTime()
                    local ok = pcall(ShowQuest, id)
                    if ok then return end
                end
            end
            -- Shift + Alt 는 Questie 원래 동작 (안 받은 퀘 숨기기)
            return orig(self, btn, ...)
        end)
    end
    local wrapped
    local function HookShift()
        if wrapped or not QuestieLoader then return end
        local ok, QF = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieFrame")
        if not ok or type(QF) ~= "table" or type(QF.CreateIconFrame) ~= "function" then return end
        wrapped = true
        local orig = QF.CreateIconFrame
        QF.CreateIconFrame = function(...)
            local fr = orig(...)
            pcall(Wrap, fr)
            return fr
        end
        local i = 1
        while _G["QuestieFrame" .. i] do pcall(Wrap, _G["QuestieFrame" .. i]); i = i + 1 end
    end
    local ev2 = CreateFrame("Frame")
    ev2:RegisterEvent("PLAYER_LOGIN")
    ev2:SetScript("OnEvent", function()
        HookShift(); HookPopup()
        C_Timer.After(3, function() HookShift(); HookPopup() end)
    end)

    SLASH_LEELQPIN1 = "/르엘퀘핀"
    SlashCmdList.LEELQPIN = function(msg)
        if msg == "디버그" then dbg = not dbg; print("|cfff2b3c2르엘|r 퀘핀 디버그 " .. (dbg and "켜짐 · 지도 아이콘에 마우스를 올려 보세요" or "꺼짐")) return end
        print("|cfff2b3c2르엘|r Questie 툴팁 연결: " .. tostring(hooked) .. " · Questie: " .. tostring(QuestieLoader ~= nil)
            .. " · Shift 클릭: 아이콘 " .. nWrapped .. "개 · 창 " .. tostring(popHooked))
    end
end)()

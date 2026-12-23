-- LeelUI / ChatLink.lua
-- 채팅 주소 복사 (A안): 디스코드 초대 · 웹 주소를 하늘색 글자로 → 누르면 그 위에 작은 복사 칸 (주소가 골라져 있어요 → Ctrl+C)
--   애드온은 클립보드에 직접 못 넣어서 Ctrl+C 는 직접 눌러야 해요
--   채팅창 (Chat.lua HookMessages) 과 귓말 창 (Messenger.lua) 이 ns.ChatLinkify 를 불러요

local _, ns = ...
local C = ns.C
local L = ns.L

local PRE = "garrmission:leelurl "        -- 게임이 모르는 링크라고 화내지 않는 종류 (BiS 공유와 같은 방식)
local COL = "ff7cc7ff"
local RUN = "[%w%-%._~:/%?#@!%$&'%(%)%*%+,;=%%]+"
-- 앞에 http 가 없어도 주소로 볼 끝 이름 (뒤에 / 가 없을 때는 앞쪽 것만)
local TLD  = { com = 1, net = 1, org = 1, kr = 1, gg = 1, tv = 1, io = 1 }
local TLD2 = { me = 1, be = 1, gl = 1, ly = 1, xyz = 1, app = 1, dev = 1, co = 1, info = 1, shop = 1, link = 1, to = 1, us = 1, jp = 1, cn = 1, tw = 1, eu = 1, de = 1, uk = 1, site = 1, page = 1 }

local function Secret(v) return issecretvalue and issecretvalue(v) and true or false end

-- 글자 덩어리 하나에서 주소가 시작하는 곳 (없으면 nil)
local function StartOf(run)
    local low = run:lower()
    local a = low:find("https?://[%w]")
    if a then return a end
    a = low:find("www%.[%w%-]+%.%a")
    if a and (a == 1 or not low:sub(a - 1, a - 1):find("[%w%.@%-]")) then return a end
    local i = 1
    while true do
        local s, e = low:find("[%w][%w%-%.]*%.%a%a+", i)
        if not s then return nil end
        local before = s > 1 and low:sub(s - 1, s - 1) or ""
        local after = low:sub(e + 1, e + 1)
        local top = low:sub(s, e):match("%.(%a+)$")
        local host = low:sub(s, e)
        if before ~= "@" and after ~= "@" and not host:find("..", 1, true) and not after:find("[%w%-]") then
            local path = after == "/" and low:sub(e + 2, e + 2):find("[%w@]")
            if TLD[top] or (path and TLD2[top]) then return s end
        end
        i = e + 1
    end
end

-- 끝에 붙은 문장 부호 떼기 (괄호는 짝이 없을 때만)
local function Trim(u)
    while true do
        local c = u:sub(-1)
        if c:find("[%.,!%?;:'~%*]") then u = u:sub(1, -2)
        elseif c == ")" and not u:find("(", 1, true) then u = u:sub(1, -2)
        else return u end
    end
end

local function Plain(s, who)
    return (s:gsub(RUN, function(run)
        if #run < 5 or not run:find(".", 1, true) then return nil end
        local a = StartOf(run)
        if not a then return nil end
        local u = Trim(run:sub(a))
        if #u < 5 then return nil end
        return run:sub(1, a - 1) .. "|c" .. COL .. "|H" .. PRE .. who .. " " .. u:gsub(":", "^") .. "|h" .. u .. "|h|r" .. run:sub(a + #u)
    end))
end

-- 링크 · 그림 · 색 코드는 그대로 두고 보통 글자에서만 찾아요
local SKIP = { H = "^|H.-|h.-|h", T = "^|T.-|t", A = "^|A.-|a", K = "^|K.-|k", c = "^|c%x%x%x%x%x%x%x%x" }
function ns.ChatLinkify(text, who)
    if type(text) ~= "string" or Secret(text) then return text end
    if ns.ChatDB and ns.db and ns.ChatDB().url == false then return text end
    if not text:find(".", 1, true) then return text end
    who = who or text:match("|Hplayer:([^:|]+)")
    who = who and who:gsub("[%s|]", "") or ""
    if who == "" then who = "-" end
    local out, i, n = {}, 1, #text
    while i <= n do
        local p = text:find("|", i, true)
        if not p then out[#out + 1] = Plain(text:sub(i), who); break end
        if p > i then out[#out + 1] = Plain(text:sub(i, p - 1), who) end
        local pat = SKIP[text:sub(p + 1, p + 1)]
        local _, e = nil, nil
        if pat then _, e = text:find(pat, p) end
        e = e or math.min(p + 1, n)
        out[#out + 1] = text:sub(p, e)
        i = e + 1
    end
    return table.concat(out)
end

local function Parse(link)
    if type(link) ~= "string" or Secret(link) or link:sub(1, #PRE) ~= PRE then return end
    local who, u = link:sub(#PRE + 1):match("^(%S+) (%S+)$")
    if not u then return end
    return (u:gsub("%^", ":")), who ~= "-" and who or nil
end
ns.ChatLinkParse = Parse

local function KindOf(u)
    local h = u:lower():gsub("^https?://", ""):gsub("^www%.", ""):match("^[^/%?#:]+") or ""
    if h == "discord.gg" or h == "discord.com" or h == "discordapp.com" then return "디스코드 주소" end
    if h == "youtube.com" or h == "m.youtube.com" or h == "youtu.be" then return "유튜브 주소" end
    return "웹 주소"
end
ns.ChatLinkKind = KindOf

----------------------------------------------------------------------
-- 복사 칸
----------------------------------------------------------------------
local pop
local function Key(parent, text)
    local k = CreateFrame("Frame", nil, parent); k:SetHeight(16)
    ns.RoundRect(k, 4, { 0.42, 0.33, 0.31 }, "BACKGROUND", 0, 0)
    ns.RoundRect(k, 4, { 0.227, 0.18, 0.169 }, "BACKGROUND", 1, 1)
    k.fs = ns.Font(k, 10, C.tx); k.fs:SetPoint("CENTER", 0, 0.5); k.fs:SetText(text)
    k:SetWidth(math.max(17, k.fs:GetStringWidth() + 11))
    return k
end

local function Build()
    pop = CreateFrame("Frame", "LeelUI_ChatUrl", UIParent)
    pop:SetFrameStrata("DIALOG"); pop:SetClampedToScreen(true); pop:EnableMouse(true)
    pop:SetSize(280, 86)
    local rim = ns.RoundRect(pop, 12, C.acc, "BACKGROUND", -1, -1); rim:SetColor(C.acc, 0.85)
    local bg = ns.RoundRect(pop, 12, { 0.118, 0.086, 0.078 }, "BACKGROUND", 0, 0); bg:SetColor({ 0.118, 0.086, 0.078 }, 0.98)
    pop.title = ns.Font(pop, 11.5, C.acc); pop.title:SetPoint("TOPLEFT", 12, -9)
    pop.who = ns.Font(pop, 11, C.tx2); pop.who:SetPoint("LEFT", pop.title, "RIGHT", 6, 0)
    local x = CreateFrame("Button", nil, pop); x:SetSize(20, 20); x:SetPoint("TOPRIGHT", -5, -5)
    x.fs = ns.Font(x, 14, C.tx2); x.fs:SetPoint("CENTER"); x.fs:SetText("×")
    x:SetScript("OnEnter", function(s) s.fs:SetTextColor(1, 1, 1) end)
    x:SetScript("OnLeave", function(s) s.fs:SetTextColor(C.tx2[1], C.tx2[2], C.tx2[3]) end)
    x:SetScript("OnClick", function() pop:Hide() end)
    local box = CreateFrame("Frame", nil, pop); box:SetHeight(26); box:SetPoint("TOPLEFT", 10, -28); box:SetPoint("TOPRIGHT", -10, -28)
    ns.RoundRect(box, 8, { 0.29, 0.23, 0.22 }, "BACKGROUND", 0, 0)
    ns.RoundRect(box, 8, { 0.07, 0.05, 0.047 }, "BACKGROUND", 1, 1)
    local e = CreateFrame("EditBox", nil, box)
    e:SetPoint("LEFT", 9, 0); e:SetPoint("RIGHT", -9, 0); e:SetHeight(20)
    e:SetAutoFocus(false); e:SetFontObject(ChatFontNormal); pcall(e.SetFont, e, ns.FONT, 12.5, "")
    e:SetTextColor(1, 1, 1)
    e:SetScript("OnTextChanged", function(s, user) if user and pop.url then s:SetText(pop.url); s:HighlightText() end end)
    e:SetScript("OnEditFocusGained", function(s) s:HighlightText() end)
    e:SetScript("OnMouseUp", function(s) s:HighlightText() end)
    e:SetScript("OnEscapePressed", function() pop:Hide() end)
    e:SetScript("OnEnterPressed", function() pop:Hide() end)
    e:SetScript("OnEditFocusLost", function() if not pop.done then pop:Hide() end end)
    e:SetScript("OnKeyDown", function(_, key)
        if (key == "C" or key == "X") and (IsControlKeyDown() or (IsMetaKeyDown and IsMetaKeyDown())) and not pop.done then
            -- 게임이 글자를 가져갈 틈을 주고 나서 닫아요
            pop.done = true
            local id = pop.id
            C_Timer.After(0.1, function()
                if pop.id ~= id then return end
                pop.k1:Hide(); pop.k2:Hide(); pop.plus:Hide()
                pop.hint:ClearAllPoints(); pop.hint:SetPoint("BOTTOMLEFT", 12, 11)
                pop.hint:SetText("복사했어요 · 브라우저에 Ctrl+V"); pop.hint:SetTextColor(0.62, 0.88, 0.54)
            end)
            C_Timer.After(0.9, function() if pop.id == id then pop:Hide() end end)
        end
    end)
    pop.edit = e
    pop.k1 = Key(pop, "Ctrl"); pop.k1:SetPoint("BOTTOMLEFT", 11, 9)
    pop.plus = ns.Font(pop, 11, C.tx2); pop.plus:SetPoint("LEFT", pop.k1, "RIGHT", 4, 0); pop.plus:SetText("+")
    pop.k2 = Key(pop, "C"); pop.k2:SetPoint("LEFT", pop.plus, "RIGHT", 4, 0)
    pop.hint = ns.Font(pop, 11, C.tx2)
    pop:SetScript("OnHide", function() pop.id = (pop.id or 0) + 1; e:ClearFocus() end)
    pop:Hide()
end

function ns.ChatUrlOpen(url, who)
    if not pop then Build() end
    pop:Hide()                                   -- 이미 떠 있으면 새로 (예약된 닫기도 취소)
    pop.url, pop.done = url, nil
    pop.title:SetText(KindOf(url))
    pop.who:SetText(who and ("· " .. who) or "")
    pop.k1:Show(); pop.k2:Show(); pop.plus:Show()
    pop.hint:ClearAllPoints(); pop.hint:SetPoint("LEFT", pop.k2, "RIGHT", 7, 0)
    pop.hint:SetText("누르면 복사되고 저절로 닫혀요"); pop.hint:SetTextColor(C.tx2[1], C.tx2[2], C.tx2[3])
    pop:SetWidth(math.max(280, math.min(440, #url * 7 + 44)))
    local s = UIParent:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    pop:ClearAllPoints(); pop:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", cx / s, cy / s + 16)
    pop:Show()
    pop.edit:SetText(url); pop.edit:SetCursorPosition(0)
    pop.edit:SetFocus(); pop.edit:HighlightText()
end

if hooksecurefunc and SetItemRef then
    hooksecurefunc("SetItemRef", function(link)
        local url, who = Parse(link)
        -- 누른 그 순간엔 채팅창이 입력칸을 만질 수 있어서 다음 프레임에 열어요
        if url then C_Timer.After(0, function() ns.ChatUrlOpen(url, who) end) end
    end)
end

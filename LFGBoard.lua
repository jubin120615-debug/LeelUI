-- LeelUI / LFGBoard.lua
-- 르엘 파티 찾기 (W2 + D + M2)
--   * 파티찾기 채널 글을 한국어로 읽어요: 던전 이름 · 줄임말 · 구하는 역할 · 선입 / 차비 / 주사위 · 남은 템 링크
--   * 블리자드 파티 찾기 목록도 같이 (마지막 검색 결과) · 파란 네모 카드 = 블리자드 [신청] · 주황 말풍선 = 채널 [귓속말]
--   * 같은 사람이 두 곳에 올리면 카드를 붙여서 "↳ 같은 사람"
--   * 오른쪽 작은 대화창 (르엘 귓말 메신저 대화 그대로) · 맨 위에 그 글 · 빠른 답장
--   * 내 BiS 던전 + 내 역할을 구하는 글 = 토끼 알림
--   * /파찾 = 열기 · 주사위 토끼 단추 펼침에도
--   * 채널 글은 5분 지나면 지워요 (3분부터 흐리게)

local ADDON, ns = ...
local L = function(s) return ns.L and ns.L(s) or s end
local MEDIA = ns.MEDIA or "Interface\\AddOns\\LeelUI\\media\\"
local PINK = { 0.95, 0.7, 0.76 }
local BLUE, BLUE_BG, BLUE_T = { 0.42, 0.66, 1 }, { 0.094, 0.133, 0.18 }, { 0.61, 0.78, 1 }
local ORG, ORG_BG, ORG_T = { 1, 0.6, 0.35 }, { 0.17, 0.12, 0.09 }, { 1, 0.75, 0.63 }
local DIM = { 0.56, 0.5, 0.48 }
local TXT = { 0.95, 0.89, 0.85 }
local ROLE_COL = { T = { { 0.17, 0.21, 0.31 }, { 0.61, 0.75, 1 } }, H = { { 0.14, 0.25, 0.17 }, { 0.56, 0.88, 0.63 } }, D = { { 0.29, 0.16, 0.16 }, { 1, 0.67, 0.6 } } }
local ROLE_NAME = { T = "탱", H = "힐", D = "딜" }
local EXPIRE, FADE = 300, 180
local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local function Whisper(text, name)
    local f = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if f and name then pcall(f, text, "WHISPER", nil, name) end
end
local function P(m) print("|cfff2b3c2[" .. L("르엘 파티 찾기") .. "]|r " .. m) end

local function DB()
    ns.db.lfgb = ns.db.lfgb or {}
    local d = ns.db.lfgb
    if d.on == nil then d.on = true end          -- 채널 읽기
    if d.toast == nil then d.toast = true end    -- 토끼 알림
    if d.sound == nil then d.sound = true end
    if d.mine == nil then d.mine = true end      -- 내 역할만
    d.watch = d.watch or {}                      -- 알림 받을 던전 (BiS 던전은 자동)
    d.mute = d.mute or {}                        -- [던전] = 그만 알림 끝 시각
    d.hide = d.hide or {}                        -- [던전] = 목록에서 숨김
    return d
end

----------------------------------------------------------------------
-- 던전 사전 (르엘 지도 자료 이름 + 줄임말)
----------------------------------------------------------------------
local ALIAS = {
    ragefire = { "성불", "성난불길", "rfc" },
    deadmines = { "폐광", "죽폐", "데드마인" },
    wailingcaverns = { "통곡", "통동" },
    shadowfang = { "그송", "그림자송곳니", "sfk" },
    stockade = { "지하감옥", "스톰감옥" },
    blackfathom = { "검은심연", "검심", "bfd" },
    gnomeregan = { "놈리건" },
    razorfenkraul = { "가시덩굴우리", "가덩", "rfk" },
    razorfendowns = { "가시덩굴구릉", "rfd" },
    sm_graveyard = { "묘지", "붉수묘지", "수도원묘지" },
    sm_library = { "도서관", "붉수도서관" },
    sm_armory = { "무기고", "붉수무기고" },
    sm_cathedral = { "대성당", "붉수대성당" },
    uldaman = { "울다만" },
    zulfarrak = { "줄파락", "zf" },
    maraudon = { "마라우돈", "마라" },
    sunkentemple = { "가라앉은사원", "아탈학카르", "아탈" },
    blackrockdepths = { "검은바위나락", "검바나", "검나", "나락", "brd" },
    lowerblackrock = { "검은바위첨탑하층", "검첨하", "검하", "검바위하층", "첨탑하층", "하층", "lbrs" },
    upperblackrock = { "검은바위첨탑상층", "검첨상", "검상", "검바위상층", "첨탑상층", "상층", "ubrs" },
    diremaul_east = { "혈투동", "혈동", "혈투의전장동", "혈장동" },
    diremaul_west = { "혈투서", "혈서", "혈투의전장서", "혈장서" },
    diremaul_north = { "혈투북", "혈북", "혈투의전장북", "혈장북", "공물" },
    scholomance = { "스칼로맨스", "스칼", "scholo" },
    stratholme = { "스트정문", "스트산자", "스트라솔름정문", "스트라솔름", "스트", "솔름정문", "솔름", "스트라정문" },
    stratholme_ud = { "스트후문", "스트언데드", "스트남작", "남작런", "후문", "솔름후문", "솔름뒷문", "솔름언데드", "뒷문" },
    moltencore = { "화심", "화산심장부", "mc" },
    onyxia = { "오닉" },
    blackwinglair = { "검둥", "검은날개", "bwl" },
    zulgurub = { "줄구룹", "zg" },
    ruinsofahnqiraj = { "안퀴폐허", "aq20" },
    templeofahnqiraj = { "안퀴사원", "aq40" },
    naxxramas = { "낙스" },
    barrowdeeps = { "지하심굴", "심굴", "지심", "barrow" },
    hyjalsummit = { "하이잘정상", "하이잘", "하정", "hyjal" },
    hallofthanes = { "영주의전당" },
    ruinsoflordaeron = { "로데론폐허", "로데론의폐허", "로폐", "폐허" },
    excavationsite = { "발굴현장", "저습지" },
    dalaran = { "달라란" },
    drownedcity = { "가라앉은도시" },
    kroldok = { "크롤도크" },
    alcazprison = { "알카즈" },
    blackmawhold = { "검은아귀" },
    shapersterrace = { "구체자" },
}
local DICT       -- { {word, key}, ... } 긴 말부터
local INFO = {}  -- [key] = { name, lo, hi }
local function Norm(s)
    s = s:lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
    return (s:gsub("[%s%(%)%-%:%.,!~%[%]]", ""))
end
local function Dict()
    if DICT then return DICT end
    local LD = _G.LeelMapDungeonData
    if not LD then return {} end
    DICT = {}
    local list = {}
    for _, d in ipairs(LD.dungeons) do list[#list + 1] = d end
    for _, d in ipairs(ns.DungeonExtra or {}) do list[#list + 1] = d end   -- 포에버 새 공격대 (르엘 던전)
    for _, d in ipairs(list) do
        INFO[d.key] = { name = (ns.EnOn and ns.EnOn()) and d.en or d.ko, lo = d.lv and d.lv[1] or 0, hi = d.lv and d.lv[2] or 60 }
        DICT[#DICT + 1] = { Norm(d.ko), d.key }
        if d.en then DICT[#DICT + 1] = { Norm(d.en), d.key } end
        for _, a in ipairs(ALIAS[d.key] or {}) do DICT[#DICT + 1] = { Norm(a), d.key } end
    end
    table.sort(DICT, function(a, b) return #a[1] > #b[1] end)
    return DICT
end
local NOT_DUNGEON = { "알카즈섬", "티어팩" }
local SM_WING = { "sm_graveyard", "sm_library", "sm_armory", "sm_cathedral" }   -- 수도원 1 · 2 · 3 · 4번방
local function DungeonOf(n)
    for _, x in ipairs(NOT_DUNGEON) do if n:find(x, 1, true) then return nil end end
    n = n:gsub("퀘스트", "퀘")   -- "퀘스트" 안의 "스트"를 스트라솔름으로 보지 않게
    if n:find("수도원", 1, true) or n:find("붉수", 1, true) then
        local num = tonumber(n:match("(%d)[%d,]*번") or "")
        if num and SM_WING[num] then return SM_WING[num] end
    end
    for _, w in ipairs(Dict()) do
        if w[1] ~= "" and n:find(w[1], 1, true) then return w[2] end
    end
end
local function DName(key) Dict(); return INFO[key] and INFO[key].name or key end
-- 던전 검색: 이름 · 영어 이름 · 줄임말 · 초성 (ㄱㄹㅇㅇ = 가라앉은)
local CHO = { "ㄱ", "ㄲ", "ㄴ", "ㄷ", "ㄸ", "ㄹ", "ㅁ", "ㅂ", "ㅃ", "ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅉ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ" }
local function DungeonMatch(key, q)
    Dict()
    local LD = _G.LeelMapDungeonData
    local function Cho(s2)
        local out, i, n = {}, 1, #s2
        while i <= n do
            local c = s2:byte(i)
            if c >= 0xE0 and c < 0xF0 and i + 2 <= n then
                local cp = (c - 0xE0) * 4096 + (s2:byte(i + 1) - 0x80) * 64 + (s2:byte(i + 2) - 0x80)
                if cp >= 0xAC00 and cp <= 0xD7A3 then out[#out + 1] = CHO[math.floor((cp - 0xAC00) / 588) + 1] else out[#out + 1] = s2:sub(i, i + 2) end
                i = i + 3
            else out[#out + 1] = s2:sub(i, i); i = i + 1 end
        end
        return table.concat(out)
    end
    local words = { DName(key) }
    for _, d in ipairs(LD and LD.dungeons or {}) do if d.key == key then words[#words + 1] = d.ko; words[#words + 1] = d.en end end
    for _, a in ipairs(ALIAS[key] or {}) do words[#words + 1] = a end
    for _, w in ipairs(words) do
        if type(w) == "string" then
            local nw = Norm(w)
            if nw:find(q, 1, true) or Cho(nw):find(q, 1, true) then return true end
        end
    end
    return false
end

-- 구하는 역할: "힐1 딜2" · "탱구" · "힐구함" → { T=1, H=1, D=2 } · "탱有" · "탱 있음" 은 빼요
local CLASS_ROLE = {
    { "흑마", "D" }, { "법사", "D" }, { "도적", "D" }, { "냥꾼", "D" }, { "사냥꾼", "D" }, { "딜러", "D" }, { "딜", "D" },
    { "힐러", "H" }, { "사제", "H" }, { "힐사", "H" }, { "힐", "H" },
    { "탱커", "T" }, { "탱", "T" },
}
local KO_NUM = { ["한"] = 1, ["두"] = 2, ["세"] = 3, ["네"] = 4 }
local function Roles(n)
    local need = {}
    local used = {}   -- 이미 읽은 자리 (딜러 안의 딜을 두 번 세지 않게)
    for _, r in ipairs(CLASS_ROLE) do
        local init = 1
        while true do
            local s1, e = n:find(r[1], init, true)
            if not s1 then break end
            init = e + 1
            if not used[s1] then
                for k = s1, e do used[k] = true end
                local rest = n:sub(e + 1, e + 15):gsub("^님", "")
                local cnt = tonumber(rest:match("^(%d)"))
                if not cnt then
                    for w, v in pairs(KO_NUM) do
                        if rest:sub(1, #w + 3) == w .. "분" or rest:sub(1, #w + 3) == w .. "명" then cnt = v end
                    end
                end
                local after = rest:gsub("^%d", "")
                local have = after:find("^有") or after:find("^있") or after:find("^완") or after:find("^ㅇ") or after:find("^o") or after:find("^초행")
                -- "전탱 · 기탱 · 드탱 · 곰탱" = 파티에 이미 있는 탱커 소개 (구 · 모 · 님이 바로 오지 않으면)
                if r[2] == "T" and s1 > 3 then
                    local prev = n:sub(s1 - 3, s1 - 1)
                    if (prev == "전" or prev == "기" or prev == "드" or prev == "곰") and not (rest:find("^구") or rest:find("^모") or rest:find("^님")) then have = true end
                end
                if not have then need[r[2]] = math.max(need[r[2]] or 0, cnt or 1) end
            end
        end
    end
    return need
end
-- 마감 글: "나락 풀" · "마감" · "구했어요"
local function IsClosed(n)
    if n:find("풀$") or n:find("풀입니다") or n:find("풀이요") or n:find("풀이에요") or n:find("풀됐") then return true end
    for _, w in ipairs({ "마감", "구인완료", "구했습니다", "구했어요", "모집완료" }) do if n:find(w, 1, true) then return true end end
end
local function IsGuild(n)
    for _, w in ipairs({ "길드원", "길드모집", "길원모집", "신규길드", "길드에서", "환영합니다" }) do if n:find(w, 1, true) then return true end end
end
local function Method(n)
    if n:find("선입", 1, true) then return "sunip" end
    if n:find("차비", 1, true) then return "greed" end
    if n:find("주사위", 1, true) or n:find("주사", 1, true) then return "roll" end
end
local METHOD_NAME = { sunip = "선입", greed = "차비", roll = "주사위" }
local function IsSale(n)
    for _, w in ipairs({ "팝니다", "팔아요", "판매", "삽니다", "구매", "wts", "wtb", "소환해드", "골드" }) do if n:find(w, 1, true) then return true end end
end

----------------------------------------------------------------------
-- 글 모으기
----------------------------------------------------------------------
local posts = {}   -- [짧은 이름] = { who, key, text, need, method, items, t, class }
local bposts = {}  -- 블리자드 파티장과 귓속말할 때 쓰는 같은 모양 (채널 글이 있으면 그걸 써요)
local function PostOf(w) return w and (posts[w] or bposts[w]) or nil end
ns.LFGPosts = function() return posts end   -- 시험용
local blz = {}     -- 블리자드 목록: { id, who, key, members{class}, n, max, need, age, t }
local Refresh, ToastCheck
local function Short(n) return type(n) == "string" and (n:gsub("%-.*$", "")) or nil end
local function Me() local n = UnitName("player"); return n end

local function OnChannel(text, author, chName, baseName, guid)
    if not DB().on then return end
    if Secret(text) or Secret(author) or type(text) ~= "string" or type(author) ~= "string" then return end
    local base = (type(baseName) == "string" and not Secret(baseName)) and baseName or chName
    if type(base) ~= "string" or Secret(base) then return end
    local isLFG = base:find("파티찾기", 1, true) or base:find("LookingForGroup", 1, true)
    -- 르엘 던전 설정: 거래 채널 파티 글도 읽기 (사고팔기 글은 아래에서 걸러요)
    local isTrade = not isLFG and ns.db and ns.db.dungeon and ns.db.dungeon.readTrade and (base:find("거래", 1, true) or base:find("Trade", 1, true))
    if not (isLFG or isTrade) then return end
    local n = Norm(text)
    -- 퀘스트 · 아이템 링크 안의 이름은 던전으로 보지 않아요 ("[스트롬의 인장]" 같은)
    local bare = Norm((text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h.-|h", " ")))
    local who0 = Short(author)
    if who0 == Me() then return end   -- 내 글은 위 "내 모집 글" 줄로만
    if IsClosed(bare) then if posts[who0] then posts[who0] = nil; if Refresh then Refresh() end end; return end   -- "하층 풀~" 같은 마감 글은 올리지 않아요
    if IsGuild(bare) then return end
    local key = DungeonOf(bare)
    if not key then return end
    local need = Roles(bare)
    if IsSale(bare) then return end
    local items = {}
    for id in text:gmatch("|Hitem:(%d+)") do items[#items + 1] = tonumber(id) end
    local who = Short(author)
    local cls
    if guid and not Secret(guid) and GetPlayerInfoByGUID then
        local ok, _, c = pcall(GetPlayerInfoByGUID, guid); if ok and not Secret(c) then cls = c end
    end
    local old = posts[who]
    posts[who] = { who = who, full = author, key = key, text = text, need = need, method = Method(n), items = items, t = time(), class = cls }
    if Refresh then Refresh() end
    if ToastCheck and who ~= Me() and not (old and old.text == text and time() - old.t < 120) then ToastCheck(posts[who]) end
end

-- 블리자드 목록 읽기 (게임이 검색해 둔 결과 그대로)
local actKey = {}
local function KeyOfAct(aid)
    if Secret(aid) or type(aid) ~= "number" then return nil end
    local key = actKey[aid]
    if key == nil then
        local okA, a = pcall(C_LFGList.GetActivityInfoTable, aid)
        local nm = okA and type(a) == "table" and (a.fullName or a.shortName)
        key = (type(nm) == "string" and not Secret(nm)) and DungeonOf(Norm(nm)) or false
        actKey[aid] = key
    end
    return key or nil
end
local ROLE_OF = { TANK = "T", HEALER = "H", DAMAGER = "D" }
local function ReadBlzRaw()
    wipe(blz)
    if not (C_LFGList and C_LFGList.GetSearchResults) then return end
    -- 판마다 돌려주는 모양이 달라요: (목록) 또는 (개수, 목록)
    local ok, a, b = pcall(C_LFGList.GetSearchResults)
    if not ok then return end
    local ids = (type(a) == "table" and a) or (type(b) == "table" and b) or nil
    if not ids or Secret(ids) then return end
    ns.lfgStat = ns.lfgStat or {}
    ns.lfgStat.raw, ns.lfgStat.gone = #ids, 0
    for _, id in ipairs(ids) do
        local okI, r = pcall(C_LFGList.GetSearchResultInfo, id)
        if okI and type(r) == "table" and r.isDelisted then ns.lfgStat.gone = ns.lfgStat.gone + 1 end
        if okI and type(r) == "table" and not r.isDelisted then
            -- 고른 던전이 여러 개일 수 있어요 (혼자 찾는 사람 "3개 선택")
            local keys, seen = {}, {}
            local acts = {}
            if type(r.activityIDs) == "table" and not Secret(r.activityIDs) then for _, x in ipairs(r.activityIDs) do acts[#acts + 1] = x end end
            if r.activityID then acts[#acts + 1] = r.activityID end
            for _, aid in ipairs(acts) do
                local k = KeyOfAct(aid)
                if k and not seen[k] then seen[k] = true; keys[#keys + 1] = k end
            end
            if #keys > 0 then
                local nm, ag = r.numMembers, r.age
                if Secret(nm) or type(nm) ~= "number" then nm = 1 end
                if Secret(ag) or type(ag) ~= "number" then ag = nil end
                local base = { id = id, members = {}, n = nm, age = ag, t = time() }
                local leader = r.leaderName
                base.who = (type(leader) == "string" and not Secret(leader)) and Short(leader) or nil
                base.full = (type(leader) == "string" and not Secret(leader)) and leader or nil
                -- 블리자드 글의 메모 (제목 · 설명) · 숨겨진 값이면 안 써요
                local function Txt(v) if type(v) == "string" and not Secret(v) and v ~= "" then return v end end
                base.note = Txt(r.comment); base.title = Txt(r.name)
                if base.note and base.title and base.note == base.title then base.title = nil end
                if base.who and base.who == Me() then keys = {} end   -- 내 블리자드 등록은 목록에서 빼요
                local soloRole
                for i2 = 1, math.min(40, nm) do   -- 공대 모집도 파티원 직업을 다 읽어요 (점 표시)
                    local okP, pi = pcall(C_LFGList.GetSearchResultPlayerInfo, id, i2)
                    if okP and type(pi) == "table" then
                        local c = pi.classFilename
                        base.members[i2] = (type(c) == "string" and not Secret(c)) and c or "?"
                        if i2 == 1 then
                            if not base.who and type(pi.name) == "string" and not Secret(pi.name) then base.who = Short(pi.name) end
                            local ar = pi.assignedRole
                            if type(ar) == "string" and not Secret(ar) then soloRole = ROLE_OF[ar] end
                            -- 혼자 등록한 사람은 고른 역할이 lfgRoles 에 있어요 (assignedRole 은 늘 딜로 와요 · 블리자드 창과 같게)
                            local lr = pi.lfgRoles
                            if type(lr) == "table" then
                                local set = {}
                                if lr.tank == true then set.T = 1 end
                                if lr.healer == true then set.H = 1 end
                                if lr.dps == true then set.D = 1 end
                                if next(set) then base.offerSet = set end
                            end
                            local lv = pi.level
                            if type(lv) == "number" and not Secret(lv) then base.lv = lv end
                        end
                    else
                        base.members[i2] = "?"
                    end
                end
                base.need = {}
                -- 혼자 등록한 사람 = 파티를 찾는 사람 (내가 파티장이면 [귓속말]로 불러요)
                base.solo = (nm <= 1) and (r.isSoloListing ~= false)
                if base.solo then
                    base.offer = soloRole
                    if not soloRole then
                        local okR, t1, h1, d1 = pcall(C_LFGList.GetSearchResultLeaderInfo, id)
                    end
                else
                    local okC, mc = pcall(C_LFGList.GetSearchResultMemberCounts, id)
                    -- 지금 파티 구성 (탱 · 힐 · 딜 수) · 블리자드 창처럼 공대 모집에도 보여 줘요
                    if okC and type(mc) == "table" then
                        local t, h, d = mc.TANK, mc.HEALER, mc.DAMAGER
                        if type(t) == "number" and type(h) == "number" and type(d) == "number" and not (Secret(t) or Secret(h) or Secret(d)) then
                            base.roles = { T = t, H = h, D = d }
                        end
                    end
                    -- 구하는 자리 = 보통 구성 - 지금 구성 (5인 · 공대 똑같이 · 「구함」 하나로)
                    --   보통 구성: 5인 탱1 힐1 딜3 · 10인 2/3/5 · 20인 3/5/12 · 25인 3/6/16 · 40인 4/10/26
                    if okC and type(mc) == "table" and base.roles then
                        local size
                        for _, aid in ipairs(acts) do
                            local okA, ai = pcall(C_LFGList.GetActivityInfoTable, aid)
                            local mx = okA and type(ai) == "table" and ai.maxNumPlayers
                            if type(mx) == "number" and not Secret(mx) and mx > 0 then size = mx break end
                        end
                        if not size or size < nm then size = nm <= 5 and 5 or nm <= 10 and 10 or nm <= 20 and 20 or nm <= 25 and 25 or 40 end
                        local TPL = { [5] = { 1, 1, 3 }, [10] = { 2, 3, 5 }, [20] = { 3, 5, 12 }, [25] = { 3, 6, 16 }, [40] = { 4, 10, 26 } }
                        local tp = TPL[size] or (size <= 5 and TPL[5]) or (size <= 10 and TPL[10]) or (size <= 20 and TPL[20]) or (size <= 25 and TPL[25]) or TPL[40]
                        local t, h, d = base.roles.T, base.roles.H, base.roles.D
                        if t < tp[1] then base.need.T = tp[1] - t end
                        if h < tp[2] then base.need.H = tp[2] - h end
                        if d < tp[3] then base.need.D = tp[3] - d end
                        base.size = size
                        -- 남은 자리보다 많이 구한다고 나오면 (예: 9/10 인데 탱1 힐1) → 「1자리 · 탱 또는 힐」
                        local left = size - nm
                        local sum = (base.need.T or 0) + (base.need.H or 0) + (base.need.D or 0)
                        if left <= 0 then base.need = {}
                        elseif sum > left then base.needOr = left end
                    end   -- 구성이 숨겨져 오면 구하는 자리는 비워 둬요 (모르는 걸 짐작하지 않아요)
                    -- 글(제목 · 메모)에 「힐러 구해요」처럼 적어 두었으면 그게 먼저예요 (계산보다 정확)
                    local said = (base.title or "") .. " " .. (base.note or "")
                    if said:find("%S") then
                        local okR, rn = pcall(Roles, Norm(said))
                        if okR and type(rn) == "table" and next(rn) then base.need = rn; base.needSaid = true end
                    end
                end
                for _, k in ipairs(keys) do
                    local e = {}
                    for kk, vv in pairs(base) do e[kk] = vv end
                    e.key = k
                    blz[#blz + 1] = e
                end
            end
        end
    end
end

-- 게임 값이 숨겨져 있어도 창이 멈추지 않게
local function ReadBlz()
    local ok = pcall(ReadBlzRaw)
    if not ok then wipe(blz) end
end

----------------------------------------------------------------------
-- 내 역할 · 내 BiS
----------------------------------------------------------------------
local function MyRole()
    local r = DB().role or (ns.GearRole and ns.GearRole()) or "melee"
    if r == "tank" then return "T" elseif r == "healer" then return "H" end
    return "D"
end
local function Goals()
    if ns.BiSGoalInfo then local ok, g, d = pcall(ns.BiSGoalInfo); if ok then return g or {}, d or {} end end
    return {}, {}
end

-- 던전별 모으기: { key, nb, nc, star }
local function Gathered()
    local now = time()
    for k, p in pairs(posts) do if now - p.t > EXPIRE then posts[k] = nil end end
    local by = {}
    local function get(k) by[k] = by[k] or { key = k, nb = 0, nc = 0, star = DB().watch[k] }; return by[k] end
    for k in pairs(DB().watch) do get(k) end   -- 즐겨찾기는 글이 없어도 늘 위에
    for _, p in pairs(posts) do get(p.key).nc = get(p.key).nc + 1 end
    for _, e in ipairs(blz) do local g = get(e.key); if e.solo then g.ns = (g.ns or 0) + 1 else g.nb = g.nb + 1 end end
    local list, hid = {}, {}
    local hide = DB().hide
    for k, v in pairs(by) do if hide[k] then hid[#hid + 1] = v else list[#list + 1] = v end end
    for k in pairs(hide) do if not by[k] then hid[#hid + 1] = { key = k, nb = 0, nc = 0 } end end
    table.sort(list, function(a, b)
        if (a.star and 1 or 0) ~= (b.star and 1 or 0) then return a.star and true or false end
        if a.nb + a.nc ~= b.nb + b.nc then return a.nb + a.nc > b.nb + b.nc end
        return tostring(DName(a.key)) < tostring(DName(b.key))
    end)
    return list, hid
end

----------------------------------------------------------------------
-- 창 (W2)
----------------------------------------------------------------------
local F, M          -- 파티 찾기 창 · 작은 대화창
local sel           -- 고른 던전
local scroll, dscroll = 0, 0
local chatWith      -- 지금 대화 상대 (짧은 이름)
local chatTabs = {} -- 최근 대화 상대 (최대 4)
local W, H, LW, CW = 860, 600, 174, 300   -- 한 판: 던전 | 글 | 대화 · 모집 글
-- 3번 시안: 어두운 유리 + 얇은 장밋빛 실선 · 단추는 납작한 분홍 글자 · 칸은 밑줄만
local C = {
    bg = { 0.055, 0.04, 0.045 }, left = { 0.055, 0.04, 0.045 }, raise = { 0.13, 0.1, 0.11 },
    tx = { 0.957, 0.925, 0.925 }, tx2 = { 0.71, 0.65, 0.66 }, tx3 = { 0.49, 0.435, 0.443 },
    acc = { 0.94, 0.65, 0.72 }, ink = { 0.17, 0.07, 0.1 }, edge = { 1, 0.92, 0.94 },
    role = { T = { 0.56, 0.69, 0.91 }, H = { 0.53, 0.81, 0.61 }, D = { 0.91, 0.6, 0.55 } },
    atlas = { T = "roleicon-tiny-tank", H = "roleicon-tiny-healer", D = "roleicon-tiny-dps" },
}
-- 선명하게: 글씨는 화면 픽셀로 딱 떨어지는 크기 (최소 10픽셀) · 그림자는 정확히 1픽셀
--   UI 배율 때문에 12 크기가 실제로 10.4픽셀처럼 소수로 그려지면 글씨가 뭉개지고 그림자가 번져 보여요
local function PxScale() local e = UIParent:GetEffectiveScale(); return (e and e > 0) and e or 1 end
local Font = function(p, sz, col)
    local e = PxScale()
    local want = math.floor((sz or 12) + 1.5)
    local px = math.max(10, math.floor(want * e + 0.5))
    local fs = ns.Font(p, px / e, col or C.tx)
    fs:SetShadowOffset(1 / e, -1 / e)
    -- 밝은 바탕(분홍 단추) 위 어두운 글씨는 그림자를 빼요 (그림자가 겹쳐 글씨가 흔들려 보여요)
    local base = fs.SetTextColor
    fs.SetTextColor = function(self, r, g, b, a)
        base(self, r, g, b, a)
        self:SetShadowColor(0, 0, 0, (0.3 * r + 0.59 * g + 0.11 * b) < 0.35 and 0 or 0.7)
    end
    local c = col or C.tx
    fs:SetTextColor(c[1], c[2], c[3])
    return fs
end
-- 둥근 판 조각: 조각마다 따로 픽셀에 붙이면 이음새에 실금 · 계단이 생겨요 → 붙이지 않고 그대로
local function Smooth(o)
    for _, t in ipairs(o and o.tex or {}) do
        if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
    end
    return o
end

local function RR2(...) return Smooth(ns.RoundRect(...)) end
-- 장밋빛 실선 (칸 사이 · 줄 사이 · 입력칸 밑줄)
local function Rule(parent, a, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK"); t:SetTexture(ns.WHITE)
    t:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], a or 0.15)
    return t
end
local function Under(f, a)
    local t = Rule(f, a or 0.3); t:SetHeight(1); t:SetPoint("BOTTOMLEFT"); t:SetPoint("BOTTOMRIGHT")
    return t
end
local function Rect(parent, r, col, a, layer, sub)
    local o = Smooth(ns.RoundRect(parent, r, col, layer or "BACKGROUND", sub or 0, 0))
    if a then o:SetColor(col, a) end
    return o
end
-- 꽉 찬 단추 (토끼 알림에서만)
local function Btn(parent, w, h, bgc, txc, label, fn)
    local b = CreateFrame("Button", nil, parent); b:SetSize(w, h)
    b.bg = Rect(b, 9, bgc, 1)
    b.t = Font(b, 11.5, txc); b.t:SetPoint("CENTER"); b.t:SetText(label)
    if w == 0 then b:SetWidth((b.t:GetStringWidth() or 30) + 24) end
    b:SetScript("OnClick", fn)
    return b
end
-- 테두리 단추 · 마우스를 올리면 분홍으로 채워져요
local function OBtn(parent, h)
    local b = CreateFrame("Button", nil, parent); b:SetSize(60, h or 26)
    b.edge = Rect(b, 6, C.acc, 0, "ARTWORK", 0)
    b.fill = RR2(b, 5, C.bg, "ARTWORK", 1, 1)
    b.t = Font(b, 11.5, C.acc); b.t:SetPoint("CENTER")
    function b:Label(s) self.t:SetText(s); self:SetWidth((self.t:GetStringWidth() or 30) + 26) end
    function b:Hot(on)
        self.edge:SetColor(C.acc, on and 0.9 or 0); self.fill:SetColor(self.under or C.bg, on and 1 or 0)
        local c = on and C.tx or (self.base or C.acc)
        self.t:SetTextColor(c[1], c[2], c[3])
    end
    b:Hot(false)
    b:SetScript("OnEnter", function(self) self:Hot(true) end)
    b:SetScript("OnLeave", function(self) self:Hot(false) end)
    return b
end
local function ClassRGB(cls)
    local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
    if c then return c.r, c.g, c.b end
    return C.tx[1], C.tx[2], C.tx[3]
end
local function Ago(sec)
    if not sec or Secret(sec) then return "" end
    local m = math.floor(sec / 60)
    return m > 0 and (L("%d분 전")):format(m) or L("방금")
end
local function Clean(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")) end

-- 역할 표시: [아이콘] 힐 1 · 오른쪽부터 채워요
local SLOT = { T = 0, H = 34, D = 68 }
local function NeedSet(holder, need, plain)
    for _, x in ipairs(holder.parts) do x.ic:Hide(); x.t:Hide() end
    local cx = 0   -- compact: 이름 옆에 붙여서 차례로
    for i2, r in ipairs({ "T", "H", "D" }) do
        local x = holder.parts[i2]
        if need[r] then
            local col = C.role[r]
            local ok = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(C.atlas[r]) and pcall(x.ic.SetAtlas, x.ic, C.atlas[r])
            local sx = holder.compact and cx or SLOT[r]
            x.ic:ClearAllPoints(); x.ic:SetPoint("LEFT", holder, "LEFT", sx, 0); x.ic:SetShown(ok and true or false)
            x.t:SetText((plain or not ok) and (L(ROLE_NAME[r]) .. (plain and "" or need[r])) or tostring(need[r])); x.t:SetTextColor(col[1], col[2], col[3])
            x.t:ClearAllPoints(); x.t:SetPoint("LEFT", holder, "LEFT", sx + (ok and 16 or 0), 0); x.t:Show()
            cx = sx + (ok and 16 or 0) + math.floor((x.t:GetStringWidth() or 8) + 0.5) + 8
        end
    end
end
local function NeedHolder(parent)
    local h = CreateFrame("Frame", nil, parent); h:SetSize(96, 16)
    h.parts = {}
    for i = 1, 3 do
        local ic = h:CreateTexture(nil, "ARTWORK"); ic:SetSize(14, 14)
        h.parts[i] = { ic = ic, t = Font(h, 12) }
        h.parts[i].t:SetJustifyH("LEFT")
    end
    return h
end

local function OpenChat(p) end   -- 아래에서
-- 블리자드 파티에 신청
--   포에버의 파티 찾기는 「바닐라식」이라 신청 · 신청자 목록이 아예 없어요 (블리자드 창도 「메시지 보내기」 · 「초대」뿐)
--   예전엔 신청 함수를 불러서 「신청했어요」라고 했지만 파티장에게는 아무것도 안 갔어요 → 이제 [신청] = 귓속말
--   파티장 귓속말 칸을 열고 「60레벨 조드 입니다. 선입 ○○ 파티 가능한가요?」를 채워 둬요 (고쳐서 Enter = 보내기)
local applyTold = false
local function ApplyBlz(e)
    if not (e and e.who) then return end
    -- 신청 창이 진짜 있는 판(본섭 방식 파티 찾기)이면 그 창을 써요
    if LFGListApplicationDialog_Show and LFGListApplicationDialog and C_LFGList and C_LFGList.GetApplications then
        local ok = pcall(LFGListApplicationDialog_Show, LFGListApplicationDialog, e.id)
        if ok and LFGListApplicationDialog:IsShown() then return end
    end
    if ns.LFGWhisper then ns.LFGWhisper({ e = e }) end
    if not applyTold then
        applyTold = true
        P(L("포에버 파티 찾기는 신청 대신 귓속말로 받아요. 채워 둔 말을 고쳐서 Enter를 누르면 파티장에게 가요."))
    end
end
-- 블리자드 파티장과 귓속말할 때 쓰는 글 모양 (채널 글이 있으면 그걸)
local function BlzPost(e)
    local p = posts[e.who]
    if p then return p end
    local note = e.title and e.note and (e.title .. "  ·  " .. e.note) or e.note or e.title
    p = { who = e.who, full = e.full or e.who, key = e.key, text = note or "", need = e.need or {}, method = nil, items = {}, t = time(), class = (e.members and e.members[1] ~= "?" and e.members[1]) or nil, blz = true, e = e }
    bposts[e.who] = p
    return p
end
local PaintRight                  -- 오른쪽 칸 (아래에서)

-- 목록 한 줄 (블리자드 · 채널 · 혼자 모두 같은 틀)
local RW
local TLW = 48   -- 왼쪽 시간 줄 자리 (시간 글자 + 점 + 세로줄)
local RRW        -- 글 줄 폭 = RW - TLW
-- 시간 줄 조각: 줄마다 왼쪽 밖에 시간 · 점 · 세로줄 (줄끼리 이어져 한 줄로 보여요)
local function TLParts(o)
    o.tlv = o:CreateTexture(nil, "ARTWORK"); o.tlv:SetTexture(ns.WHITE); o.tlv:SetWidth(1)
    o.tlv:SetPoint("TOPLEFT", o, "TOPLEFT", -(TLW - 40), 0); o.tlv:SetPoint("BOTTOMLEFT", o, "BOTTOMLEFT", -(TLW - 40), -2)
    o.tlv:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.22)
end
local function MakeRow(i)
    local r = CreateFrame("Button", nil, F.feed); r:SetSize(RRW, 54)
    r.hl = Rect(r, 10, C.raise, 0)
    -- 같은 사람 한 덩어리 상자 (채널 + 블리자드 둘 다)
    r.boxE = Rect(r, 9, C.acc, 0, "BACKGROUND", 0)
    r.boxF = RR2(r, 8, { 0.13, 0.09, 0.1 }, "BACKGROUND", 1, 1); r.boxF:SetColor({ 0.13, 0.09, 0.1 }, 0)
    TLParts(r)
    r.tm = Font(r, 10, C.tx3); r.tm:SetJustifyH("RIGHT"); r.tm:SetWidth(34); r.tm:SetPoint("TOPRIGHT", r, "TOPLEFT", -(TLW - 34), -12)
    r.dot = r:CreateTexture(nil, "OVERLAY"); r.dot:SetTexture(MEDIA .. "circle"); r.dot:SetSize(9, 9); r.dot:SetPoint("CENTER", r, "TOPLEFT", -(TLW - 40) + 0.5, -16)
    r.dotIn = r:CreateTexture(nil, "OVERLAY", nil, 1); r.dotIn:SetTexture(MEDIA .. "circle"); r.dotIn:SetSize(5, 5); r.dotIn:SetPoint("CENTER", r.dot, "CENTER"); r.dotIn:SetVertexColor(C.bg[1], C.bg[2], C.bg[3], 1)
    r.who2 = Font(r, 10.5, C.acc); r.who2:SetWordWrap(false)
    -- 혼자 찾는 사람 줄 맨 앞 사람 모양 (머리 동그라미 + 어깨) · 색 = 직업색
    r.pIco = CreateFrame("Frame", nil, r); r.pIco:SetSize(12, 13)
    r.pIco.head = r.pIco:CreateTexture(nil, "ARTWORK"); r.pIco.head:SetTexture(MEDIA .. "circle"); r.pIco.head:SetSize(6, 6); r.pIco.head:SetPoint("TOP", 0, 0)
    r.pIco.bodyF = CreateFrame("Frame", nil, r.pIco); r.pIco.bodyF:SetSize(12, 6); r.pIco.bodyF:SetPoint("BOTTOM", 0, 0)
    r.pIco.body = RR2(r.pIco.bodyF, 3, { 1, 1, 1 }, "ARTWORK", 0, 0)
    r.pIco:Hide()
    -- 출처 꼬리표 (이름 옆 작은 알약): 채널 = 주황 · 블리자드 = 파랑
    r.tag = CreateFrame("Frame", nil, r); r.tag:SetSize(30, 15)
    r.tag.bg = RR2(r.tag, 3, { 1, 1, 1 }, "BACKGROUND", 1, 0)
    r.tag.t = Font(r.tag, 9.5); r.tag.t:SetPoint("CENTER", 0, 0)
    r.desc2 = Font(r, 11, C.tx2); r.desc2:SetJustifyH("LEFT"); r.desc2:SetWordWrap(false); r.desc2:SetWidth(RRW - 10 - (10 + 58 + 14))
    r.btn2 = OBtn(r, 26); r.btn2:Hide()
    r.sep = r:CreateTexture(nil, "ARTWORK"); r.sep:SetTexture(ns.WHITE); r.sep:SetHeight(1)
    r.sep:SetPoint("TOPLEFT", 8, 0); r.sep:SetPoint("TOPRIGHT", -8, 0); r.sep:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.1)
    r.name = Font(r, 13); r.name:SetPoint("TOPLEFT", 10, -10); r.name:SetWordWrap(false); r.name:SetJustifyH("LEFT")
    r.bis = Font(r, 10.5, C.acc); r.bis:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
    r.src = Font(r, 10.5, C.tx3); r.src:SetWordWrap(false); r.src:SetJustifyH("LEFT")
    r.btn = OBtn(r, 26); r.btn:SetPoint("RIGHT", -10, 0)
    -- 윗줄 오른쪽: 탱 · 힐 · 딜 자리 (단추 왼쪽)
    r.need = NeedHolder(r); r.need.compact = true
    -- 아랫줄: 원문은 두 줄까지 · 단추 앞까지 넓게
    r.desc = Font(r, 11, C.tx2); r.desc:SetPoint("TOPLEFT", 10, -32); r.desc:SetJustifyH("LEFT"); r.desc:SetJustifyV("TOP"); r.desc:SetWordWrap(true)
    r.desc:SetWidth(RRW - 10 - (10 + 58 + 14))
    if r.desc.SetMaxLines then r.desc:SetMaxLines(2) end
    r.dots = {}
    for k = 1, 5 do
        local d = r:CreateTexture(nil, "ARTWORK"); d:SetTexture(MEDIA .. "circle"); d:SetSize(10, 10)
        r.dots[k] = d
    end
    local function on(self) self.hl:SetColor(C.raise, 1); self.btn.under = C.raise; self.btn:Hot(true); if self.tip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); self.tip(GameTooltip); GameTooltip:Show() end end
    local function off(self) self.hl:SetColor(C.raise, 0); self.btn.under = nil; self.btn:Hot(false); GameTooltip:Hide() end
    r:SetScript("OnEnter", on); r:SetScript("OnLeave", off)
    r.btn:SetScript("OnEnter", function() on(r) end); r.btn:SetScript("OnLeave", function() if not r:IsMouseOver() then off(r) end end)
    return r
end
local function RowCommon(r, name, cls, src)
    r.name:SetText(name or "?"); r.name:SetTextColor(ClassRGB(cls))
    local nw = r.name.GetUnboundedStringWidth and r.name:GetUnboundedStringWidth() or r.name:GetStringWidth() or 80
    r.name:SetWidth(math.min(nw, 130) + 2)
    r.src:SetText(src or ""); r.src:ClearAllPoints()
    r.bis:SetText("")
    -- 윗줄: 이름 · [채널/블리자드] · 방식 · 구하는 자리 (시간은 왼쪽 시간 줄에)
    r.tag:ClearAllPoints(); r.tag:SetPoint("LEFT", r.name, "RIGHT", 6, 0); r.tag:Hide()
    r.src:SetPoint("LEFT", r.name, "RIGHT", 7, 0)
    r:SetAlpha(1); r.tip = nil
    -- 한 줄짜리 (혼자 찾는 사람) · 두 줄짜리
    r.one = false; r:SetHeight(50)
    r.name:ClearAllPoints(); r.name:SetPoint("TOPLEFT", 10, -9); r.desc:Show()
    r.desc:ClearAllPoints(); r.desc:SetPoint("TOPLEFT", 10, -29)
    for _, d in ipairs(r.dots) do d:Hide() end
    -- 한 덩어리 표시는 기본 끔
    r.merged = nil
    r.boxE:SetColor(C.acc, 0); r.boxF:SetColor({ 0.13, 0.09, 0.1 }, 0)
    r.desc2:Hide(); r.btn2:Hide(); r.pIco:Hide()
    r.btn:ClearAllPoints(); r.btn:SetPoint("RIGHT", -10, 0)
end
-- 시간 줄: 왼쪽 시간 글자 + 점 색 (주황 = 채널 · 파랑 = 블리자드 · 분홍 = 같은 사람 둘 다)
local function TLMark(r, sec, kind)
    local m = sec and math.floor(sec / 60) or 0
    r.tm:SetText(m < 1 and L("방금") or (L("%d분")):format(m))
    local c = kind == "c" and { 0.95, 0.69, 0.49 } or kind == "m" and C.acc or kind == "s" and { 0.55, 0.49, 0.5 } or { 0.56, 0.69, 0.91 }
    r.dot:SetVertexColor(c[1], c[2], c[3], 1)
    r.tm:Show(); r.dot:Show(); r.dotIn:Show(); r.tlv:Show()
    -- 한 줄짜리(혼자 찾는 사람)는 점 · 시간을 줄 가운데에
    r.tm:ClearAllPoints(); r.dot:ClearAllPoints()
    if r.one then
        r.tm:SetPoint("RIGHT", r, "LEFT", -(TLW - 34), 0); r.dot:SetPoint("CENTER", r, "LEFT", -(TLW - 40) + 0.5, 0)
    else
        r.tm:SetPoint("TOPRIGHT", r, "TOPLEFT", -(TLW - 34), -12); r.dot:SetPoint("CENTER", r, "TOPLEFT", -(TLW - 40) + 0.5, -16)
    end
end
local function SetTag(r, kind)
    local c = kind == "ch" and { 0.95, 0.69, 0.49 } or kind == "solo" and { 0.72, 0.66, 0.67 } or { 0.56, 0.69, 0.91 }
    r.tag.t:SetText(kind == "ch" and L("채널") or kind == "solo" and L("혼자") or L("블리자드")); r.tag.t:SetTextColor(c[1], c[2], c[3])
    r.tag.bg:SetColor(c, 0.16)
    r.tag:SetWidth(math.floor((r.tag.t:GetStringWidth() or 24) + 10)); r.tag:Show()
    -- 방식 글자 → 구하는 자리 차례로 꼬리표 뒤에
    r.src:ClearAllPoints(); r.src:SetPoint("LEFT", r.tag, "RIGHT", 6, 0)
    local sw = (r.src:GetText() or "") ~= "" and math.floor((r.src:GetStringWidth() or 0) + 0.5) or 0
    r.src:SetWidth(math.max(1, sw))
    r.need:ClearAllPoints(); r.need:SetPoint("LEFT", r.src, "RIGHT", sw > 0 and 6 or -1, 0)
end
local function OneLine(r)
    r.one = true; r:SetHeight(34)
    r.name:ClearAllPoints(); r.name:SetPoint("LEFT", 10, 0); r.desc:Hide()
end
local function Act(r, label, fn)
    local used = 10 + r.name:GetWidth() + 7 + ((r.bis:GetText() or "") ~= "" and ((r.bis:GetStringWidth() or 0) + 7) or 0)
    r.btn:Label(label); r.btn:SetWidth(58); r.btn:Hot(false)
    -- 칸 고정: 이름 · 출처 | 역할 | 단추
    if not r.tag:IsShown() then
        r.src:SetWidth(math.max(30, RRW - used - (10 + 58 + 14 + 96) - 6))
        r.need:ClearAllPoints(); r.need:SetPoint("TOPRIGHT", r, "TOPRIGHT", -(10 + 58 + 14), -10)
    end
    -- 원문이 길면 두 줄 (줄 높이도 같이)
    if not r.one then
        local th = r.desc:GetStringHeight() or 14
        local lines = th > 22 and 2 or 1
        r.desc:SetHeight(lines == 2 and 30 or 15)
        r:SetHeight(lines == 2 and 66 or 50)
    end
    r.btn:SetScript("OnClick", fn); r:SetScript("OnClick", fn)
end
-- 초대할 수 있는지 (블리자드 창과 같게: 혼자이거나 파티장 · 부공대장일 때만)
local function CanInvite()
    if not (IsInGroup and IsInGroup()) then return true end
    return (UnitIsGroupLeader and UnitIsGroupLeader("player")) or (UnitIsGroupAssistant and UnitIsGroupAssistant("player")) or false
end
ns.LFGCanInvite = CanInvite
local function Invite(n)
    if not n then return end
    if not CanInvite() then P(L("파티장만 초대할 수 있어요. 귓속말로 물어봐 주세요.")); return end
    if C_PartyInfo and C_PartyInfo.InviteUnit then pcall(C_PartyInfo.InviteUnit, n) elseif InviteUnit then pcall(InviteUnit, n) end
end
local function PaintBlz(r, e, pairWith)
    if e.solo then
        RowCommon(r, e.who, e.members[1] ~= "?" and e.members[1] or nil, L("혼자") .. (e.lv and (", Lv " .. e.lv) or ""))
        NeedSet(r.need, e.offerSet or (e.offer and { [e.offer] = 1 }) or {}, true)
        r.src:SetText(e.lv and ("Lv " .. e.lv) or "")
        OneLine(r)
        -- 혼자 올린 사람 = 초대 (내가 파티원이면 초대가 안 돼서 [귓속말])
        if CanInvite() then Act(r, L("초대"), function() Invite(e.full or e.who) end)
        else Act(r, L("귓속말"), function() if ns.LFGWhisper then ns.LFGWhisper({ e = e }) end end) end
        -- 한 줄: 이름(최대 110) · Lv 44 · 역할 · ……… [초대]  (레벨이 잘리지 않게)
        local nw = r.name.GetUnboundedStringWidth and r.name:GetUnboundedStringWidth() or r.name:GetStringWidth() or 80
        r.name:SetWidth(math.min(nw, 110) + 2)
        -- BC안: 맨 앞 사람 모양(직업색) · 이름은 흰색 · Lv · 역할 · [초대]
        local cr, cg, cb = ClassRGB(e.members[1] ~= "?" and e.members[1] or nil)
        r.pIco.head:SetVertexColor(cr, cg, cb, 1); r.pIco.body:SetColor({ cr, cg, cb }, 1)
        r.pIco:ClearAllPoints(); r.pIco:SetPoint("LEFT", 8, 0); r.pIco:Show()
        r.name:ClearAllPoints(); r.name:SetPoint("LEFT", 26, 0); r.name:SetTextColor(C.tx[1], C.tx[2], C.tx[3])
        -- 레벨 칸은 글자 길이 그대로 (Act 가 이름이 길 때 좁혀서 "Lv..."로 잘리던 것)
        local lw = r.src.GetUnboundedStringWidth and r.src:GetUnboundedStringWidth() or r.src:GetStringWidth() or 36
        r.src:SetWidth(math.max(44, math.ceil(lw) + 4))
        r.need:ClearAllPoints(); r.need:SetPoint("LEFT", r.src, "RIGHT", 8, 0)
        r.btn:ClearAllPoints(); r.btn:SetPoint("RIGHT", -10, 0)
        return
    end
    RowCommon(r, e.who, e.members[1] ~= "?" and e.members[1] or nil, "")
    NeedSet(r.need, e.need or {})
    SetTag(r, "bz")
    local cls = {}
    for k = 1, 5 do local c = e.members[k]; if c and c ~= "?" then local lc = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c]; cls[#cls + 1] = type(lc) == "string" and lc or c end end
    local nn = tonumber(e.n) or 1
    r.desc:SetText(L("파티") .. " " .. (nn > 5 and (L("%d명")):format(nn) or (nn .. "/5")))
    -- 파티원은 직업색 점 다섯 개 (빈 자리는 어둡게)
    local dx = (r.desc:GetStringWidth() or 60) + 16
    if nn <= 5 then
        for k = 1, 5 do
            local d = r.dots[k]
            d:ClearAllPoints(); d:SetPoint("TOPLEFT", r, "TOPLEFT", math.floor(dx + (k - 1) * 13), -32)
            local c = e.members[k]
            if c then local cr, cg, cb = ClassRGB(c ~= "?" and c or nil); d:SetVertexColor(cr, cg, cb, 1) else d:SetVertexColor(0.25, 0.21, 0.22, 1) end
            d:Show()
        end
    end
    r.tip = function(tt)
        tt:SetText(e.who or "?", ClassRGB(e.members[1] ~= "?" and e.members[1] or nil))
        tt:AddLine(L("블리자드 파티") .. ", " .. Ago(e.age), C.tx3[1], C.tx3[2], C.tx3[3])
        if #cls > 0 then tt:AddLine(table.concat(cls, ", "), C.tx[1], C.tx[2], C.tx[3], true) end
        if e.title then tt:AddLine(e.title, C.acc[1], C.acc[2], C.acc[3], true) end
        if e.note then tt:AddLine(e.note, C.tx[1], C.tx[2], C.tx[3], true) end
    end
    -- 포에버엔 신청이 없어서 [신청] · [귓속말]을 하나로: [귓속말] = 파티장 귓속말 칸 + 말 채워 두기
    Act(r, L("귓속말"), function() ApplyBlz(e) end)
    -- 블리자드 글 메모 한 줄
    local note = e.title and e.note and (e.title .. "  ·  " .. e.note) or e.note or e.title
    r:SetHeight(68)
    r.btn:ClearAllPoints(); r.btn:SetPoint("TOPRIGHT", -10, -7)
    if note then
        r.desc2:ClearAllPoints(); r.desc2:SetPoint("TOPLEFT", 10, -48)
        r.desc2:SetText(note); r.desc2:Show()
    end
    r.btn2:Hide()
    -- 같은 사람이 채널에도 올렸으면 한 덩어리: 이름 한 번 · 블리자드 줄 + 채널 줄 · [신청] [귓속말]
    if pairWith then
        local p = pairWith
        r.merged = true
        r.tag:Hide()
        r.src:SetText("|cfff0a6b8" .. L("같은 사람, 글 2개") .. "|r")
        r.src:ClearAllPoints(); r.src:SetPoint("LEFT", r.name, "RIGHT", 7, 0)
        local sw = math.floor((r.src:GetStringWidth() or 0) + 0.5); r.src:SetWidth(sw)
        r.need:ClearAllPoints(); r.need:SetPoint("LEFT", r.src, "RIGHT", 8, 0)
        r.boxE:SetColor(C.acc, 0.3); r.boxF:SetColor({ 0.13, 0.09, 0.1 }, 0.9)
        r.desc2:ClearAllPoints(); r.desc2:SetPoint("TOPLEFT", 10, -47)
        r.desc2:SetText("|cfff2b07e" .. L("채널") .. "|r  " .. Clean(p.text)); r.desc2:Show()
        r.desc:SetText("|cff8fb0e8" .. L("블리자드") .. "|r  " .. (nn > 5 and (L("%d명")):format(nn) or (nn .. "/5")))
        r.desc:SetHeight(15)
        -- 글이 길어졌으니 파티원 점도 글 뒤로 다시 (겹치지 않게)
        local dx2 = (r.desc:GetStringWidth() or 60) + 12
        for k = 1, 5 do
            local d = r.dots[k]
            if d:IsShown() then d:ClearAllPoints(); d:SetPoint("LEFT", r.desc, "LEFT", math.floor(dx2 + (k - 1) * 13), 0) end
        end
        r:SetHeight(68)
        r.btn:ClearAllPoints(); r.btn:SetPoint("TOPRIGHT", -10, -7)
        r.btn2:Hide()   -- 블리자드 · 채널 둘 다 같은 사람이라 [귓속말] 하나면 돼요
        local tip0 = r.tip
        r.tip = function(tt) tip0(tt); tt:AddLine(" "); tt:AddLine(L("채널에도 올린 글:"), C.acc[1], C.acc[2], C.acc[3]); tt:AddLine(Clean(p.text), C.tx[1], C.tx[2], C.tx[3], true) end
    end
end
local function PaintChan(r, p, goals, paired)
    local a = time() - p.t
    local src = p.method and L(METHOD_NAME[p.method]) or ""
    RowCommon(r, p.who, p.class, src)
    NeedSet(r.need, p.need)
    SetTag(r, "ch")
    local q = Clean(p.text)
    r.desc:SetText(q)
    src = L("채널") .. ", " .. Ago(a) .. (src ~= "" and (", " .. src) or "")
    local hit, names = false, {}
    for _, id in ipairs(p.items) do
        local n, _, qq = GetItemInfo(id)
        local col = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[qq or 1]
        names[#names + 1] = (col and col.hex or "|cffffffff") .. "[" .. (n or "…") .. "]|r"
        if goals[id] then hit = true end
    end
    if hit then
        local m0 = p.method and L(METHOD_NAME[p.method]) or ""
        r.src:SetText("|cfff0a6b8★ " .. L("내 BiS") .. "|r" .. (m0 ~= "" and ("  " .. m0) or ""))
        SetTag(r, "ch")
    end
    r.tip = function(tt)
        tt:SetText(p.who, ClassRGB(p.class))
        tt:AddLine(q, C.tx[1], C.tx[2], C.tx[3], true)
        if #names > 0 then tt:AddLine(table.concat(names, " "), 1, 1, 1, true) end
        tt:AddLine(src, C.tx3[1], C.tx3[2], C.tx3[3])
    end
    Act(r, L("귓속말"), function() OpenChat(p) end)
    r:SetAlpha(a > FADE and 0.55 or 1)
end

-- 왼쪽 던전 줄
local function DRow(i)
    local d = F.drows[i]
    if d then return d end
    d = CreateFrame("Button", nil, F.left); d:SetSize(LW, 32)
    d:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    d.bg = d:CreateTexture(nil, "BACKGROUND", nil, 2); d.bg:SetTexture(ns.WHITE); d.bg:SetAllPoints()
    if not (d.bg.SetGradient and CreateColor and pcall(d.bg.SetGradient, d.bg, "HORIZONTAL", CreateColor(C.acc[1], C.acc[2], C.acc[3], 0.22), CreateColor(C.acc[1], C.acc[2], C.acc[3], 0))) then
        d.bg:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.12)
    end
    d.bar = d:CreateTexture(nil, "ARTWORK"); d.bar:SetTexture(ns.WHITE); d.bar:SetWidth(2); d.bar:SetPoint("TOPLEFT"); d.bar:SetPoint("BOTTOMLEFT"); d.bar:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 1)
    d.hv = d:CreateTexture(nil, "BACKGROUND", nil, 1); d.hv:SetTexture(ns.WHITE); d.hv:SetAllPoints(); d.hv:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.07); d.hv:Hide()
    d.st = Font(d, 12, C.acc); d.st:SetPoint("CENTER", d, "LEFT", 19, 0); d.st:SetText("★")
    d.n = Font(d, 12, C.tx2); d.n:SetPoint("LEFT", 30, 0); d.n:SetWidth(LW - 56); d.n:SetJustifyH("LEFT"); d.n:SetWordWrap(false)
    d.c = Font(d, 10.5, C.tx3); d.c:SetPoint("RIGHT", -12, 0)
    d:SetScript("OnEnter", function(self)
        self.hv:SetShown(not self.on)
        if not self.on then self.n:SetTextColor(C.tx[1], C.tx[2], C.tx[3]) end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.full or "", 1, 1, 1)
        GameTooltip:AddLine(self.gone and L("누르면 다시 보여요") or L("오른쪽 클릭: 즐겨찾기 · 숨기기"), 0.8, 0.75, 0.73)
        GameTooltip:Show()
    end)
    d:SetScript("OnLeave", function(self) self.hv:Hide(); if not self.on then local c = self.gone and C.tx3 or C.tx2; self.n:SetTextColor(c[1], c[2], c[3]) end; GameTooltip:Hide() end)
    F.drows[i] = d
    return d
end
-- 묶음 제목 (즐겨찾기 · 글 있는 던전 · 숨긴 던전)
local function DHead(i)
    local h = F.dheads[i]
    if h then return h end
    h = CreateFrame("Frame", nil, F.left); h:SetSize(LW, 22)
    h.t = Font(h, 10.5, C.tx3); h.t:SetPoint("BOTTOMLEFT", 16, 4)
    h.c = Font(h, 10.5, C.tx3); h.c:SetPoint("BOTTOMRIGHT", -12, 4)
    F.dheads[i] = h
    return h
end

-- 오른쪽 클릭 메뉴 (B안)
local DMenu
local function MenuItem(i)
    local b = DMenu.items[i]
    if b then return b end
    b = CreateFrame("Button", nil, DMenu); b:SetHeight(28)
    b.hv = b:CreateTexture(nil, "BACKGROUND"); b.hv:SetTexture(ns.WHITE); b.hv:SetAllPoints(); b.hv:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.14); b.hv:Hide()
    b.k = Font(b, 11.5, C.acc); b.k:SetPoint("CENTER", b, "LEFT", 20, 0)
    b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(14, 14); b.ic:SetPoint("CENTER", b, "LEFT", 20, 0)
    b.t = Font(b, 12, C.tx); b.t:SetPoint("LEFT", 34, 0)
    b.x = Font(b, 10.5, C.tx3); b.x:SetPoint("RIGHT", -12, 0)
    b.sep = DMenu:CreateTexture(nil, "ARTWORK"); b.sep:SetTexture(ns.WHITE); b.sep:SetHeight(1); b.sep:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.12)
    b:SetScript("OnEnter", function(self) self.hv:Show() end)
    b:SetScript("OnLeave", function(self) self.hv:Hide() end)
    DMenu.items[i] = b
    return b
end
local function OpenDMenu(row)
    local key = row.key
    if not key then return end
    if not DMenu then
        DMenu = CreateFrame("Frame", nil, F); DMenu:SetFrameStrata("FULLSCREEN_DIALOG"); DMenu:SetWidth(206); DMenu:EnableMouse(true)
        DMenu.e = Rect(DMenu, 8, C.acc, 0.45, "BACKGROUND", 0)
        DMenu.f = RR2(DMenu, 7, { 0.04, 0.027, 0.031 }, "BACKGROUND", 1, 1); DMenu.f:SetColor({ 0.04, 0.027, 0.031 }, 0.97)
        DMenu.h = Font(DMenu, 11, C.acc); DMenu.h:SetPoint("TOPLEFT", 14, -10); DMenu.h:SetWidth(180); DMenu.h:SetJustifyH("LEFT"); DMenu.h:SetWordWrap(false)
        DMenu.hl = DMenu:CreateTexture(nil, "ARTWORK"); DMenu.hl:SetTexture(ns.WHITE); DMenu.hl:SetHeight(1); DMenu.hl:SetPoint("TOPLEFT", 0, -28); DMenu.hl:SetPoint("TOPRIGHT", 0, -28); DMenu.hl:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.15)
        DMenu.items = {}
        -- 밖을 누르거나 1.5초 넘게 마우스가 떠나 있으면 닫혀요
        local away = 0
        DMenu:SetScript("OnUpdate", function(self, el)
            if self:IsMouseOver(8, -8, -8, 8) then away = 0 else away = away + el; if away > 1.5 then self:Hide() end end
        end)
        DMenu:SetScript("OnShow", function() away = 0 end)
        DMenu:RegisterEvent("GLOBAL_MOUSE_DOWN")
        DMenu:SetScript("OnEvent", function(self) if self:IsShown() and not self:IsMouseOver() then self:Hide() end end)
        F:HookScript("OnHide", function() DMenu:Hide() end)
    end
    local d = DB()
    local fav = d.watch[key]
    local muted = (d.mute[key] or 0) > time()
    local function close() DMenu:Hide(); Refresh(); if PaintRight then PaintRight() end end
    local list = {}
    if row.gone then
        list[#list + 1] = { "Interface\\Buttons\\UI-CheckBox-Check", L("다시 보이기"), nil, function() d.hide[key] = nil; close() end }
    else
        list[#list + 1] = { "★", fav and L("즐겨찾기 빼기") or L("즐겨찾기 추가"), nil, function() d.watch[key] = (not fav) or nil; close() end }
    end
    list[#list + 1] = { "Interface\\Buttons\\UI-GuildButton-PublicNote-Up", L("이 던전으로 모집 글 쓰기"), nil, function()
        sel = key; F.picked = key; scroll = 0
        if M then M.mode = "post" end
        close()
    end }
    if not row.gone then
        list[#list + 1] = "-"
        list[#list + 1] = { "Interface\\Buttons\\UI-GroupLoot-Pass-Up", L("숨기기"), L("목록에서 빼기"), function()
            d.hide[key] = true
            if sel == key then sel = nil; F.picked = nil end
            close()
        end }
    end
    for _, b in ipairs(DMenu.items) do b:Hide(); b.sep:Hide() end
    DMenu.h:SetText(row.full or DName(key))
    local y, n, gap = 32, 0, false
    for _, it in ipairs(list) do
        if it == "-" then gap = true
        else
            n = n + 1
            local b = MenuItem(n)
            if gap then
                b.sep:ClearAllPoints(); b.sep:SetPoint("TOPLEFT", DMenu, "TOPLEFT", 10, -(y + 3)); b.sep:SetPoint("TOPRIGHT", DMenu, "TOPRIGHT", -10, -(y + 3)); b.sep:Show()
                y = y + 7; gap = false
            end
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -y); b:SetPoint("TOPRIGHT", 0, -y)
            local tex = it[1]:find("\\") and it[1]
            b.k:SetText(tex and "" or it[1]); b.ic:SetShown(tex and true or false)
            if tex then b.ic:SetTexture(tex); b.ic:SetDesaturated(true); b.ic:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 1) end
            b.t:SetText(it[2]); b.x:SetText(it[3] or "")
            b:SetScript("OnClick", it[4]); b.hv:Hide(); b:Show()
            y = y + 28
        end
    end
    DMenu:SetHeight(y + 6)
    local x, cy = GetCursorPosition()
    local e = DMenu:GetEffectiveScale() or 1
    DMenu:ClearAllPoints(); DMenu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / e + 2, cy / e - 2)
    DMenu:SetClampedToScreen(true)
    DMenu:Show()
end

local function CatName(cid)
    local okI, info = pcall(C_LFGList.GetLfgCategoryInfo, cid)
    local nm = okI and type(info) == "table" and info.name
    if type(nm) == "string" and not Secret(nm) then return nm end
end
local function Search()
    -- 르엘 던전 창이 [공격대] 쪽이면 게임의 "공격대" 분류로
    local raid = ns.DungeonRX and ns.DungeonRX.Tab() == "raid"
    local function Want(nm)
        if not nm then return false end
        if raid then return nm:find("공격대", 1, true) or nm:find("Raid", 1, true) end
        return nm:find("던전", 1, true) or nm:find("Dungeon", 1, true)
    end
    if F.lastSearch and C_LFGList and C_LFGList.Search and Want(C_LFGList.GetLfgCategoryInfo and CatName(F.lastSearch[1])) then
        local ok = pcall(C_LFGList.Search, unpack(F.lastSearch))
        if ok then P(L("블리자드 목록을 다시 찾는 중")) return end
    end
    -- 처음이면: 게임의 "던전" 분류로 직접 찾아요 (이 단추를 누른 순간이라 게임이 허락해요)
    if C_LFGList and C_LFGList.Search and C_LFGList.GetAvailableCategories then
        local okC, cats = pcall(C_LFGList.GetAvailableCategories)
        if okC and type(cats) == "table" then
            for _, cid in ipairs(cats) do
                local nm = CatName(cid)
                if Want(nm) then
                    local lang = C_LFGList.GetLanguageSearchFilter and select(2, pcall(C_LFGList.GetLanguageSearchFilter)) or nil
                    local okS = pcall(C_LFGList.Search, cid, 0, 0, lang)
                    if not okS then okS = pcall(C_LFGList.Search, cid) end
                    if okS then P(raid and L("블리자드 공격대 목록을 찾는 중") or L("블리자드 던전 목록을 찾는 중")); return end
                end
            end
        end
    end
    P(L("블리자드 파티 찾기 창에서 [던전]을 한 번 눌러 주세요 · 그 결과가 여기에도 같이 떠요"))
end

local function TextBtn(parent, label, size, col)
    local b = CreateFrame("Button", nil, parent); b:SetHeight(22)
    b.t = Font(b, size or 11.5, col or C.tx2); b.t:SetPoint("CENTER"); b.t:SetText(label)
    b:SetWidth((b.t:GetStringWidth() or 30) + 8)
    b.col = col or C.tx2
    b:SetScript("OnEnter", function(self) self.t:SetTextColor(C.tx[1], C.tx[2], C.tx[3]) end)
    b:SetScript("OnLeave", function(self) self.t:SetTextColor(self.col[1], self.col[2], self.col[3]) end)
    return b
end

local function WowPaint()
    -- 르엘 던전 창이 와우 모양이면: 분홍 유리 → 와우 금색 · 어두운 갈색 (창을 처음 만들 때 한 번)
    if not (ns.WowOn and ns.WowOn()) or C.wow then return end
    C.wow = true
    C.acc = { 1, 0.82, 0 }; C.edge = { 1, 0.93, 0.75 }; C.ink = { 0.2, 0.12, 0.02 }
    C.bg = { 0.07, 0.06, 0.05 }; C.left = { 0.085, 0.07, 0.055 }; C.raise = { 0.17, 0.13, 0.08 }
    C.tx2 = { 0.86, 0.8, 0.68 }; C.tx3 = { 0.6, 0.55, 0.45 }
    PINK[1], PINK[2], PINK[3] = 1, 0.82, 0
end
local function Build()
    WowPaint()
    RW = W - LW - 16 - CW - 1
    RRW = RW - TLW
    F = CreateFrame("Frame", "LeelUI_LFGBoard", UIParent)
    F:SetSize(W, H); F:SetFrameStrata("DIALOG"); F:SetToplevel(true); F:SetClampedToScreen(true)
    local pt = DB().point
    if pt then F:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4]) else F:SetPoint("RIGHT", UIParent, "RIGHT", -380, 40) end
    -- 창 왼쪽 위를 화면 픽셀에 딱 맞춰요 (반 픽셀에 걸리면 창 전체가 흐려져요)
    F.Snap = function()
        if F.leelDocked then return end   -- 르엘 던전 창 안에 붙어 있을 땐 그 창 자리를 따라가요
        local e = F:GetEffectiveScale()
        local l, t = F:GetLeft(), F:GetTop()
        if not (l and t and e and e > 0) then return end
        local x, y = math.floor(l * e + 0.5) / e, math.floor(t * e + 0.5) / e
        F:ClearAllPoints(); F:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        DB().point = { "TOPLEFT", "BOTTOMLEFT", x, y }
    end
    F:EnableMouse(true); F:SetMovable(true); F:RegisterForDrag("LeftButton")
    F:SetScript("OnDragStart", F.StartMoving)
    F:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        F.Snap()
    end)
    local sh = F:CreateTexture(nil, "BACKGROUND", nil, -8); sh:SetTexture(MEDIA .. "tile_glow"); sh:SetPoint("TOPLEFT", -20, 20); sh:SetPoint("BOTTOMRIGHT", 20, -20); sh:SetVertexColor(0, 0, 0, 0.8)
    local pf, pe = ns.RoundPlate(F, 14, { C.bg[1], C.bg[2], C.bg[3], 0.90 }   -- 고급 유리: 게임이 은은히 비치게 (90%) · 장밋빛 실선 테두리
       , { C.acc[1], C.acc[2], C.acc[3], 0.42 })
    Smooth(pf); Smooth(pe)
    -- 유리 빛: 위쪽 가장자리 얇은 빛 줄 + 위에서 아래로 옅어지는 광택
    local gl = F:CreateTexture(nil, "BORDER"); gl:SetTexture(ns.WHITE); gl:SetHeight(1)
    gl:SetPoint("TOPLEFT", 14, -1); gl:SetPoint("TOPRIGHT", -14, -1); gl:SetVertexColor(1, 1, 1, 0.26)
    local sh = F:CreateTexture(nil, "BORDER"); sh:SetTexture(ns.WHITE)
    sh:SetPoint("TOPLEFT", 1, -2); sh:SetPoint("TOPRIGHT", -1, -2); sh:SetHeight(140)
    if not (sh.SetGradient and CreateColor and pcall(sh.SetGradient, sh, "VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 0.9, 0.94, 0.05))) then sh:SetVertexColor(1, 1, 1, 0.02) end
    -- 왼쪽: 던전 목록
    local left = CreateFrame("Frame", nil, F); left:SetPoint("TOPLEFT", 1, -1); left:SetPoint("BOTTOMLEFT", 1, 1); left:SetWidth(LW)
    -- 바탕은 큰 판 하나 · 칸 사이엔 얇은 세로선만
    local lv = left:CreateTexture(nil, "ARTWORK"); lv:SetTexture(ns.WHITE); lv:SetWidth(1); lv:SetPoint("TOPRIGHT"); lv:SetPoint("BOTTOMRIGHT"); lv:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.15)
    left:EnableMouseWheel(true)
    left:SetScript("OnMouseWheel", function(_, d) dscroll = math.max(0, dscroll - d); Refresh() end)
    F.left = left; F.drows = {}; F.dheads = {}
    local ic = left:CreateTexture(nil, "ARTWORK"); ic:SetTexture(MEDIA .. "roll_sub_lfg"); ic:SetSize(20, 20)
    local t = Font(left, 11, C.acc); t:SetPoint("LEFT", ic, "RIGHT", 6, 0); t:SetText("L E E L  ·  " .. L("파티 찾기"))
    -- 아이콘 + 글자 묶음을 왼쪽 칸 가운데에
    local gw = 20 + 6 + math.floor((t:GetStringWidth() or 120) + 0.5)
    ic:SetPoint("TOPLEFT", math.max(6, math.floor((LW - gw) / 2)), -14)
    local sb = CreateFrame("EditBox", nil, left); sb:SetPoint("TOPLEFT", 12, -46); sb:SetSize(LW - 24, 30)
    sb:SetAutoFocus(false); sb:SetFont(ns.FONT, 12, ""); sb:SetTextInsets(2, 22, 0, 0); sb:SetMaxLetters(30)
    Under(sb, 0.3)
    sb.ph = Font(sb, 11.5, C.tx3); sb.ph:SetPoint("LEFT", 2, 0); sb.ph:SetText(L("던전 검색"))
    sb.x = TextBtn(sb, "×", 13, C.tx3); sb.x:SetPoint("RIGHT", -2, 0); sb.x:Hide()
    sb.x:SetScript("OnClick", function() sb:SetText(""); sb:ClearFocus() end)
    sb:SetScript("OnTextChanged", function(self)
        local tx = self:GetText() or ""
        self.ph:SetShown(tx == ""); self.x:SetShown(tx ~= "")
        F.q = Norm(tx); dscroll = 0; Refresh()
    end)
    sb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    sb:SetScript("OnEnterPressed", function(self) if F.first then sel = F.first; scroll = 0 end; self:ClearFocus(); Refresh() end)
    F.sb = sb
    F.ldEmpty = Font(left, 11, C.tx3); F.ldEmpty:SetPoint("TOPLEFT", 14, -92); F.ldEmpty:SetWidth(LW - 24); F.ldEmpty:SetJustifyH("LEFT")
    F.ldEmpty:SetText(L("아직 글이 없어요"))
    local hb = CreateFrame("Button", nil, left); hb:SetHeight(28); hb:SetPoint("BOTTOMLEFT", 0, 32); hb:SetPoint("BOTTOMRIGHT", 0, 32)
    local hbl = Rule(hb, 0.12); hbl:SetHeight(1); hbl:SetPoint("TOPLEFT"); hbl:SetPoint("TOPRIGHT")
    hb.t = Font(hb, 10.5, C.tx3); hb.t:SetPoint("LEFT", 16, 0)
    hb.b = Font(hb, 10.5, C.acc); hb.b:SetPoint("RIGHT", -12, 0)
    hb:SetScript("OnClick", function() F.showHidden = not F.showHidden; dscroll = 0; Refresh() end)
    hb:SetScript("OnEnter", function(self) self.t:SetTextColor(C.tx[1], C.tx[2], C.tx[3]) end)
    hb:SetScript("OnLeave", function(self) self.t:SetTextColor(C.tx3[1], C.tx3[2], C.tx3[3]) end)
    hb:Hide()
    F.hidBtn = hb
    local gear = TextBtn(left, L("설정"), 10.5, C.tx3); gear:SetPoint("BOTTOMLEFT", 10, 8)
    gear:SetScript("OnClick", function() if ns.ToggleHub then ns:ToggleHub("LeelUI_LFGBoard") end end)
    -- 오른쪽 머리
    -- [새로 찾기] = 화살표 + 테두리 단추 · 3분 지나면 분홍으로 꽉 차요 (A안)
    local rf = CreateFrame("Button", nil, F); rf:SetHeight(26); rf:SetPoint("TOPRIGHT", F, "TOPRIGHT", -(CW + 1 + 12), -11)
    rf.edge = Rect(rf, 6, C.acc, 0, "ARTWORK", 0)
    rf.fill = RR2(rf, 5, C.bg, "ARTWORK", 1, 1)
    rf.ic = rf:CreateTexture(nil, "OVERLAY"); rf.ic:SetTexture("Interface\\Buttons\\UI-RefreshButton"); rf.ic:SetSize(14, 14); rf.ic:SetPoint("LEFT", 10, 0); rf.ic:SetDesaturated(true)
    rf.t = Font(rf, 11.5); rf.t:SetPoint("LEFT", rf.ic, "RIGHT", 5, 0); rf.t:SetText(L("새로 찾기"))
    rf:SetWidth(math.floor((rf.t:GetStringWidth() or 50) + 38))
    rf.age = Font(F, 10.5, C.tx3); rf.age:SetPoint("RIGHT", rf, "LEFT", -8, 0)
    function rf:Paint()
        local over = self:IsMouseOver()
        local fg = over and C.tx or C.acc
        self.edge:SetColor(C.acc, (self.stale or over) and 0.9 or 0)
        self.fill:SetColor(self.stale and { 0.22, 0.12, 0.15 } or C.bg, (self.stale or over) and 1 or 0)
        self.t:SetTextColor(fg[1], fg[2], fg[3]); self.ic:SetVertexColor(fg[1], fg[2], fg[3], 1)
    end
    rf:SetScript("OnClick", Search)
    rf:SetScript("OnEnter", function(self) self:Paint() end)
    rf:SetScript("OnLeave", function(self) self:Paint() end)
    rf:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(L("블리자드 목록 새로 찾기"), 1, 1, 1)
        GameTooltip:AddLine(L("블리자드 목록은 마지막으로 검색한 순간의 사진이에요 · 시간이 지나면 내려간 파티가 빠져서 줄어들어요"), 0.8, 0.75, 0.73, true)
        GameTooltip:AddLine(L("게임 규칙상 자동으로는 못 찾아요 · 누를 때만"), 0.8, 0.75, 0.73, true)
        local st = ns.lfgStat
        if st and st.raw then GameTooltip:AddLine((L("받은 목록 %d · 내려감 %d · 던전 %d")):format(st.raw, st.gone or 0, #blz), C.tx2[1], C.tx2[2], C.tx2[3]) end
        GameTooltip:Show()
    end)
    rf:HookScript("OnLeave", function() GameTooltip:Hide() end)
    F.rf = rf
    F.title = Font(F, 14, C.tx); F.title:SetPoint("TOPLEFT", LW + 18, -17); F.title:SetWidth(RW - 170); F.title:SetJustifyH("LEFT"); F.title:SetWordWrap(false)
    -- 전체 · 내 역할만 (밑줄 탭)
    F.tabs = {}
    local tx = LW + 18
    for i, lab in ipairs({ "전체", "내 역할만" }) do
        local b = CreateFrame("Button", nil, F); b:SetHeight(26); b:SetPoint("TOPLEFT", tx, -56)
        b.t = Font(b, 12, C.tx3); b.t:SetPoint("TOPLEFT", 0, -2); b.t:SetText(L(lab))
        b.u = b:CreateTexture(nil, "ARTWORK"); b.u:SetTexture(ns.WHITE); b.u:SetHeight(1); b.u:SetPoint("BOTTOMLEFT"); b.u:SetPoint("BOTTOMRIGHT"); b.u:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 1)
        b:SetScript("OnClick", function() DB().mine = (i == 2); scroll = 0; Refresh() end)
        F.tabs[i] = b
        tx = tx + 90
    end
    -- 목록 칸
    -- 가로 구분선 (가운데 칸 · 오른쪽 칸 같은 높이)
    local dv = F:CreateTexture(nil, "ARTWORK"); dv:SetTexture(ns.WHITE); dv:SetHeight(1)
    dv:SetPoint("TOPLEFT", LW + 1, -82); dv:SetPoint("TOPRIGHT", -(CW + 1), -82); dv:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.15)
    local feed = CreateFrame("Frame", nil, F); feed:SetPoint("TOPLEFT", LW + 8, -88); feed:SetPoint("BOTTOMRIGHT", -(CW + 1 + 8), 30)
    feed:SetClipsChildren(true); feed:EnableMouseWheel(true)
    feed:SetScript("OnMouseWheel", function(_, d) scroll = math.max(0, scroll - d); Refresh() end)
    F.feed = feed
    F.rows = {}
    F.empty = Font(feed, 12, C.tx3); F.empty:SetPoint("TOP", 0, -60); F.empty:SetWidth(RW - 40)
    -- 아래 상태 줄
    F.status = Font(F, 10.5, C.tx3); F.status:SetPoint("BOTTOMLEFT", LW + 18, 11)
    F.when = Font(F, 10.5, C.tx3); F.when:SetPoint("BOTTOMRIGHT", -(CW + 1 + 14), 11)
    tinsert(UISpecialFrames, "LeelUI_LFGBoard")
    F:SetScript("OnShow", function() F.Snap(); ReadBlz(); Refresh(); if M and not M.hosted then M:Show(); PaintRight() end; if ns.LFGPillUpdate then ns.LFGPillUpdate() end end)
    F:SetScript("OnHide", function() if M and not M.hosted then M:Hide() end; if ns.LFGPillUpdate then ns.LFGPillUpdate() end end)
    -- 블리자드 검색 기억 ([새로 찾기]로 다시)
    if C_LFGList and C_LFGList.Search then
        hooksecurefunc(C_LFGList, "Search", function(...) F.lastSearch = { ... } end)
    end
    local acc = 0
    F:SetScript("OnUpdate", function(_, el) acc = acc + el; if acc > 3 then acc = 0; ReadBlz(); Refresh() end end)
end

local function Fold()
    if F.fold then return F.fold end
    -- 시간 줄 머리줄 모양: "혼자 찾는 사람 3 ............ 접기 ▴"
    local fb = CreateFrame("Button", nil, F.feed); fb:SetSize(RRW, 30)
    TLParts(fb)
    fb.t = Font(fb, 10.5, C.tx3); fb.t:SetPoint("BOTTOMLEFT", 2, 6)
    fb.h = Font(fb, 10.5, C.tx3); fb.h:SetPoint("BOTTOMRIGHT", -10, 6)
    fb:SetScript("OnClick", function() F.soloOpen = not F.soloOpen; Refresh() end)
    fb:SetScript("OnEnter", function(self) self.t:SetTextColor(C.tx[1], C.tx[2], C.tx[3]); self.h:SetTextColor(C.acc[1], C.acc[2], C.acc[3]) end)
    fb:SetScript("OnLeave", function(self) self.t:SetTextColor(C.tx3[1], C.tx3[2], C.tx3[3]); self.h:SetTextColor(C.tx3[1], C.tx3[2], C.tx3[3]) end)
    F.fold = fb
    return fb
end

local function RefreshRaw()
    if not (F and F:IsShown()) then return end
    local list, hidL = Gathered()
    F.hidden = hidL
    if not sel or not (function() for _, g in ipairs(list) do if g.key == sel then return true end end end)() then
        if not (sel and F.picked == sel) then sel = list[1] and list[1].key end
    end
    -- 검색 중이면: 글이 없는 던전까지 모든 던전에서 찾아요
    local q = F.q or ""
    if q ~= "" then
        local have = {}
        for _, g in ipairs(list) do have[g.key] = g end
        local found = {}
        local LD = _G.LeelMapDungeonData
        for _, d in ipairs(LD and LD.dungeons or {}) do
            if DungeonMatch(d.key, q) then found[#found + 1] = have[d.key] or { key = d.key, nb = 0, nc = 0 } end
        end
        table.sort(found, function(a, b)
            if (a.nb + a.nc > 0) ~= (b.nb + b.nc > 0) then return a.nb + a.nc > 0 end
            return tostring(DName(a.key)) < tostring(DName(b.key))
        end)
        list = found
    end
    F.first = list[1] and list[1].key
    -- 왼쪽 던전 줄 (즐겨찾기 묶음 · 글 있는 던전 · 숨긴 던전 보기)
    for _, d in ipairs(F.drows) do d:Hide() end
    for _, h in ipairs(F.dheads) do h:Hide() end
    local hid = F.hidden or {}
    if #hid == 0 then F.showHidden = false end
    local items = {}
    if F.showHidden and q == "" then
        items[#items + 1] = { head = L("숨긴 던전"), n = #hid }
        for _, g in ipairs(hid) do items[#items + 1] = { g = g, gone = true } end
    elseif q ~= "" then
        for _, g in ipairs(list) do items[#items + 1] = { g = g } end
    else
        local nf = 0
        for _, g in ipairs(list) do if g.star then nf = nf + 1 end end
        if nf > 0 then items[#items + 1] = { head = L("즐겨찾기"), n = nf } end
        local other = false
        for _, g in ipairs(list) do
            if nf > 0 and not g.star and not other then other = true; items[#items + 1] = { head = L("글 있는 던전") } end
            items[#items + 1] = { g = g }
        end
    end
    local top, bottom = -88, H - 66
    -- 스크롤: 넘치는 만큼만
    local function hgt(it) return it.head and 22 or 32 end
    local total = 0
    for _, it in ipairs(items) do total = total + hgt(it) end
    local room = bottom + top
    local maxScroll = 0
    do local acc2 = total; while acc2 > room and maxScroll < #items do maxScroll = maxScroll + 1; acc2 = acc2 - hgt(items[maxScroll]) end end
    dscroll = math.min(dscroll, maxScroll)
    local y, nr, nh = top, 0, 0
    for idx = dscroll + 1, #items do
        local it = items[idx]
        if -y + hgt(it) > bottom then break end
        if it.head then
            nh = nh + 1
            local h = DHead(nh)
            h:ClearAllPoints(); h:SetPoint("TOPLEFT", F.left, "TOPLEFT", 0, y)
            h.t:SetText(it.head); h.c:SetText(it.n or ""); h:Show()
        else
            nr = nr + 1
            local g = it.g
            local d = DRow(nr)
            d:ClearAllPoints(); d:SetPoint("TOPLEFT", F.left, "TOPLEFT", 0, y)
            d.on = (not it.gone) and g.key == sel
            d.gone = it.gone
            -- 긴 이름은 줄여요: "붉은십자군 수도원 - 무기고" = "붉은십자군 무기고"
            local full = DName(g.key)
            local a2, b2 = tostring(full):match("^(.-)%s+%-%s+(.+)$")
            local short = a2 and ((a2:match("^(%S+)") or a2) .. " " .. b2) or full
            d.n:SetText(short)
            d.key = g.key; d.full = full
            d.st:SetShown(g.star and not it.gone and true or false)
            local cnt = g.nb + g.nc
            if it.gone then d.c:SetText(L("되살리기")); d.c:SetTextColor(C.acc[1], C.acc[2], C.acc[3])
            else d.c:SetText(cnt > 0 and cnt or ""); d.c:SetTextColor(C.tx3[1], C.tx3[2], C.tx3[3]) end
            d.bg:SetShown(d.on); d.bar:SetShown(d.on); d.hv:Hide()
            local col = d.on and C.tx or it.gone and C.tx3 or C.tx2
            d.n:SetTextColor(col[1], col[2], col[3])
            local key, gone = g.key, it.gone
            d:SetScript("OnClick", function(self, btn)
                if btn == "RightButton" then OpenDMenu(self) return end
                if gone then DB().hide[key] = nil; Refresh() return end
                sel = key; F.picked = key; scroll = 0; if F.sb then F.sb:ClearFocus() end; Refresh()
            end)
            d:Show()
        end
        y = y - hgt(it)
    end
    -- 아래: 숨긴 던전 n · 보기 / 접기
    F.hidBtn:SetShown(#hid > 0 and q == "")
    F.hidBtn.t:SetText(L("숨긴 던전") .. " " .. #hid)
    F.hidBtn.b:SetText(F.showHidden and L("접기") or L("보기"))
    F.ldEmpty:SetShown(nr == 0)
    F.ldEmpty:SetText(q ~= "" and L("찾는 던전이 없어요") or L("아직 글이 없어요"))
    F.title:SetText(sel and DName(sel) or L("파티 찾기"))
    -- 탭
    local mine = DB().mine
    local role = MyRole()
    F.tabs[2].t:SetText(L("내 역할만") .. ", " .. L(ROLE_NAME[role]))
    for i, b in ipairs(F.tabs) do
        local on = (i == 2) == (mine and true or false)
        b:SetWidth((b.t:GetStringWidth() or 40))
        local col = on and C.tx or C.tx3
        b.t:SetTextColor(col[1], col[2], col[3]); b.u:SetShown(on)
    end
    F.tabs[2]:ClearAllPoints(); F.tabs[2]:SetPoint("LEFT", F.tabs[1], "RIGHT", 18, 0)
    -- 줄: 블리자드 + 채널 섞어서 (최신 먼저) · 같은 사람은 붙여서
    for _, r in ipairs(F.rows) do r:Hide() end
    if F.fold then F.fold:Hide() end
    F.tlh = F.tlh or {}
    for _, h in ipairs(F.tlh) do h:Hide() end
    local nh = 0
    local items, byWho, solos = {}, {}, {}
    for _, e in ipairs(blz) do
        if e.key == sel and e.solo then solos[#solos + 1] = { kind = "b", e = e, t = time() - (tonumber(e.age) or 0) }
        elseif e.key == sel and (not mine or e.need[role] or not next(e.need)) then items[#items + 1] = { kind = "b", e = e, t = time() - (tonumber(e.age) or 0) }; if e.who then byWho[e.who] = items[#items] end end
    end
    for _, p in pairs(posts) do
        if p.key == sel and (not mine or p.need[role] or not next(p.need)) then
            local it = { kind = "c", p = p, t = p.t }
            local b = byWho[p.who]
            if b then b.pair = it; it.paired = true end
            items[#items + 1] = it
        end
    end
    table.sort(items, function(a, b) return a.t > b.t end)
    local seq = {}
    for _, it in ipairs(items) do
        if it.kind == "b" then
            if it.pair and it.pair.t > it.t then it.t = it.pair.t end   -- 한 덩어리는 둘 중 최근 시각
            seq[#seq + 1] = it
        elseif not it.paired then seq[#seq + 1] = it end
    end
    table.sort(seq, function(a, b) return a.t > b.t end)
    -- 시간 묶음 머리줄: 방금 (1분 안) · 몇 분 전 · 오래된 글 (흐리게)
    do
        local out, last = {}, nil
        local now = time()
        for _, it in ipairs(seq) do
            local a = now - it.t
            local g = a < 60 and 1 or a < FADE and 2 or 3
            if g ~= last then out[#out + 1] = { kind = "head", g = g }; last = g end
            out[#out + 1] = it
        end
        seq = out
    end
    -- 혼자 파티를 찾는 사람: 한 줄로 접어 둬요 (내가 파티장이면 펼쳐서)
    if #solos > 0 then
        table.sort(solos, function(a, b) return a.t > b.t end)
        local lead = IsInGroup() and UnitIsGroupLeader and UnitIsGroupLeader("player")
        if F.soloOpen == nil and lead then F.soloOpen = true end
        seq[#seq + 1] = { kind = "fold", n = #solos }
        if F.soloOpen then for _, it in ipairs(solos) do seq[#seq + 1] = it end end
    end
    local goals = Goals()
    scroll = math.min(scroll, math.max(0, #seq - 1))
    local y, n = 0, 0
    -- 내 모집 글 (맨 위 고정 · 30분 지나면 저절로 내려요)
    local my = DB().my
    if my and time() - my.t > 1800 then DB().my = nil; my = nil end
    if not F.myRow then
        local m = CreateFrame("Frame", nil, F.feed); m:SetSize(RW, 96)
        m.edge = Rect(m, 12, C.acc, 1, "BACKGROUND", 1)
        m.fill = RR2(m, 11, { 0.165, 0.114, 0.125 }, "BACKGROUND", 2, 1.5)
        m.h = Font(m, 12.5, C.acc); m.h:SetPoint("TOPLEFT", 12, -11); m.h:SetText(L("내 모집 글"))
        m.when = Font(m, 10.5, C.tx3); m.when:SetPoint("LEFT", m.h, "RIGHT", 8, 0)
        m.badge = CreateFrame("Frame", nil, m); m.badge:SetSize(70, 18); m.badge:SetPoint("TOPRIGHT", -12, -9)
        m.badge.bg = Rect(m.badge, 9, C.acc, 1); m.badge.t = Font(m.badge, 10.5, C.ink); m.badge.t:SetPoint("CENTER")
        m.tx = Font(m, 11.5, C.tx2); m.tx:SetPoint("TOPLEFT", 12, -32); m.tx:SetWidth(RW - 24); m.tx:SetJustifyH("LEFT"); m.tx:SetWordWrap(false)
        m.rep = CreateFrame("Button", nil, m); m.rep:SetSize(96, 26); m.rep:SetPoint("BOTTOMLEFT", 12, 10)
        m.rep.bg = Rect(m.rep, 9, C.acc, 1); m.rep.t = Font(m.rep, 11.5, C.ink); m.rep.t:SetPoint("CENTER")
        m.rep:SetScript("OnClick", function() local R2 = ns.LFGRight; if R2 then R2.Repost() end end)
        m.fix = OBtn(m, 26); m.fix:Label(L("고치기")); m.fix:SetPoint("LEFT", m.rep, "RIGHT", 6, 0)
        m.fix:SetScript("OnClick", function() if M then M.mode = "post"; PaintRight() end end)
        m.drop = OBtn(m, 26); m.drop:Label(L("내리기")); m.drop:SetPoint("BOTTOMRIGHT", -12, 10)
        m.drop:SetScript("OnClick", function() local R2 = ns.LFGRight; if R2 then R2.Drop() end end)
        m.blz = OBtn(m, 26); m.blz:Label(L("블리자드에도 올리기")); m.blz:SetPoint("RIGHT", m.drop, "LEFT", -6, 0)
        m.blz:SetScript("OnClick", function() local R2 = ns.LFGRight; local my2 = DB().my; if R2 and my2 then R2.ListBlizz(my2.key, my2.text) end end)
        F.myRow = m
    end
    if my and scroll == 0 then
        local m = F.myRow
        local onBlz = my.blz and ns.LFGRight and ns.LFGRight.Active()
        F.myRow.blz:SetShown(not (ns.LFGRight and ns.LFGRight.Active()))
        m.when:SetText(Ago(time() - my.t) .. ", " .. tostring(DName(my.key)) .. (onBlz and (", " .. L("블리자드에도 올라감")) or ""))
        m.badge:SetShown((my.wh or 0) > 0); m.badge.t:SetText((L("귓속말 %d")):format(my.wh or 0))
        m.tx:SetText(my.text)
        local wait = 120 - (time() - my.t)
        if wait > 0 then m.rep.bg:SetColor(C.raise, 1); m.rep.t:SetTextColor(C.tx3[1], C.tx3[2], C.tx3[3]); m.rep.t:SetText((L("%d:%02d 뒤")):format(math.floor(wait / 60), wait % 60))
        else m.rep.bg:SetColor(C.acc, 1); m.rep.t:SetTextColor(C.ink[1], C.ink[2], C.ink[3]); m.rep.t:SetText(L("다시 올리기")) end
        m:ClearAllPoints(); m:SetPoint("TOPLEFT", F.feed, "TOPLEFT", 0, 0); m:Show()
        y = 104
    else F.myRow:Hide() end
    local fh = F.feed:GetHeight() or (H - 106)
    for i = scroll + 1, #seq do
        local it = seq[i]
        if it.kind == "head" then
            nh = nh + 1
            local h = F.tlh[nh]
            if not h then
                h = CreateFrame("Frame", nil, F.feed); h:SetSize(RRW, 24)
                TLParts(h)
                h.t = Font(h, 10.5, C.acc); h.t:SetPoint("BOTTOMLEFT", 2, 4)
                F.tlh[nh] = h
            end
            h.t:SetText(L(({ "지금", "몇 분 전", "오래된 글" })[it.g]))
            local hc = it.g == 3 and C.tx3 or C.acc
            h.t:SetTextColor(hc[1], hc[2], hc[3])
            h:ClearAllPoints(); h:SetPoint("TOPLEFT", F.feed, "TOPLEFT", TLW, -y); h:Show()
            y = y + 24
        elseif it.kind == "fold" then
            local fb = Fold()
            fb.t:SetText((L("혼자 찾는 사람 %d")):format(it.n))
            fb.h:SetText(F.soloOpen and L("접기") or L("펼치기"))   -- ▴ ▾ 는 게임 글꼴에 없어서 네모로 깨져요
            fb:ClearAllPoints(); fb:SetPoint("TOPLEFT", F.feed, "TOPLEFT", TLW, -y); fb:Show()
            y = y + 30
        else
            n = n + 1
            local r = F.rows[n] or MakeRow(n)
            F.rows[n] = r
            if it.kind == "b" then PaintBlz(r, it.e, it.pair and it.pair.p) else PaintChan(r, it.p, goals, it.paired) end
            TLMark(r, time() - it.t, (it.kind == "b" and it.pair) and "m" or it.kind)
            if it.e and it.e.solo then r.tm:Hide(); r.dot:Hide(); r.dotIn:Hide() end   -- 사람 줄은 시간 점 없이 (세로줄만 이어져요)
            if time() - it.t >= FADE then r:SetAlpha(0.5) end
            r.sep:SetShown(false)
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", F.feed, "TOPLEFT", TLW, -y)
            r:Show()
            y = y + r:GetHeight() + (r.merged and 6 or 2)
        end
        if y > fh + 60 then break end
    end
    F.empty:SetShown(#seq == 0 and y == 0)
    if M and M:IsShown() and M.mode == "post" then PaintRight() end
    F.empty:SetText(mine and L("내 역할을 구하는 글이 아직 없어요") or L("이 던전 글이 아직 없어요"))
    local nc = 0
    for _ in pairs(posts) do nc = nc + 1 end
    F.status:SetText((L("채널 %d, 블리자드 %d")):format(nc, #blz))
    local st, ago = ns.lfgStat or {}, nil
    if st.t then ago = time() - st.t end
    F.when:SetText("")
    -- 단추 옆 시간 · 찾은 지 오래되면 단추가 분홍으로
    local stale = not ago or ago > 180
    local rf = F.rf
    if not ago then rf.age:SetText(L("아직 안 찾음"))
    else local m = math.floor(ago / 60); rf.age:SetText(m < 1 and L("방금") or (L("%d분 전")):format(m)) end
    local ac = stale and C.acc or C.tx3
    rf.age:SetTextColor(ac[1], ac[2], ac[3])
    rf.stale = stale
    rf:Paint()
end

function Refresh()
    local ok, err = pcall(RefreshRaw)
    if not ok and not F.errSaid then F.errSaid = true; P(L("보드를 그리다 문제가 생겼어요: ") .. tostring(err)) end
end

----------------------------------------------------------------------
-- 오른쪽 칸 (한 판 A) · [대화 | 모집 글]
----------------------------------------------------------------------
local PaintChat
local R = {}   -- 오른쪽 칸 도우미 (지역 변수 수를 아끼려고 한 상자에)
ns.LFGRight = R
function R.ShortD(key)
    local full = DName(key)
    local a2, b2 = tostring(full):match("^(.-)%s+%-%s+(.+)$")
    return a2 and ((a2:match("^(%S+)") or a2) .. " " .. b2) or full
end
function R.Cut(s, n)
    if #s <= n then return s end
    local i = n
    while i > 1 do local c = s:byte(i + 1); if c and c >= 0x80 and c < 0xC0 then i = i - 1 else break end end
    return s:sub(1, i)
end
function R.Channel()
    for _, nm in ipairs({ "파티찾기", "LookingForGroup" }) do
        local ok, id = pcall(GetChannelName, nm)
        if ok and type(id) == "number" and id > 0 then return id end
    end
    for i = 1, 20 do
        local ok, id, name = pcall(GetChannelName, i)
        if ok and type(name) == "string" and (name:find("파티찾기", 1, true) or name:find("LookingForGroup", 1, true)) then return id end
    end
end
function R.GroupN() return math.max(1, (IsInGroup() and GetNumGroupMembers and GetNumGroupMembers()) or 1) end
-- 채널 문장 만들기: "스칼로맨스 탱1 힐1 구해요 (3/5) 주사위 귓주세요"
function R.Compose()
    local c = M.cnt
    local parts = { R.ShortD(M.key or sel or "") }
    local roles = {}
    for _, r in ipairs({ "T", "H", "D" }) do if (c[r] or 0) > 0 then roles[#roles + 1] = L(ROLE_NAME[r]) .. c[r] end end
    parts[#parts + 1] = (#roles > 0 and table.concat(roles, " ") .. " " or "") .. L("구해요")
    parts[#parts + 1] = "(" .. R.GroupN() .. "/5)"
    for _, word in ipairs(R.Chips()) do if M.pick[word] then parts[#parts + 1] = word end end
    local memo = M.memo and M.memo:GetText() or ""
    if memo ~= "" then parts[#parts + 1] = memo end
    parts[#parts + 1] = L("귓주세요")
    return table.concat(parts, " ")
end
function R.Refill()
    if M.edited then return end
    M.prev:SetText(R.Compose()); M.edited = false
end
-- 블리자드 "파티 만들기" 창을 던전 · 설명을 채워서 열어요 (등록은 게임 규칙상 직접 눌러야 해요)
function R.OpenBlizz(key, text)
    local cid, aid
    if C_LFGList and C_LFGList.GetAvailableCategories then
        local okC, cats = pcall(C_LFGList.GetAvailableCategories)
        if okC and type(cats) == "table" then
            for _, c in ipairs(cats) do
                local okI, info = pcall(C_LFGList.GetLfgCategoryInfo, c)
                local nm = okI and type(info) == "table" and info.name
                if type(nm) == "string" and not Secret(nm) and (nm:find("던전", 1, true) or nm:find("Dungeon", 1, true)) then cid = c; break end
            end
        end
    end
    if cid and C_LFGList.GetAvailableActivities then
        local okA, acts = pcall(C_LFGList.GetAvailableActivities, cid)
        if okA and type(acts) == "table" then for _, a in ipairs(acts) do if KeyOfAct(a) == key then aid = a; break end end end
    end
    R.SetRoles()
    if PVEFrame_ShowFrame then pcall(PVEFrame_ShowFrame, "GroupFinderFrame", LFGListPVEStub) end
    local LF = _G.LFGListFrame
    local ec = LF and LF.EntryCreation
    if ec and LFGListEntryCreation_Show and cid then
        pcall(LFGListEntryCreation_Show, ec, LF.baseFilters, cid, 0)
        if aid and LFGListEntryCreation_Select then pcall(LFGListEntryCreation_Select, ec, nil, nil, nil, aid) end
        local d = ec.Description
        local eb = d and (d.EditBox or d)
        if eb and eb.SetText then pcall(eb.SetText, eb, text) end
        P(L("블리자드 파티 만들기 창을 채워 뒀어요 · [등록]을 눌러 주세요"))
    else
        P(L("블리자드 파티 찾기 창(I)에서 등록해 주세요 · 설명은 채널 글과 같게 쓰면 돼요"))
    end
end
-- 블리자드 파티 찾기에 바로 등록 (단추를 누른 순간이라 게임이 허락해요) · 안 되면 등록 창을 열어요
function R.ActOf(key)
    local cid, aid
    if not (C_LFGList and C_LFGList.GetAvailableCategories) then return end
    local okC, cats = pcall(C_LFGList.GetAvailableCategories)
    if okC and type(cats) == "table" then
        for _, c in ipairs(cats) do
            local okI, info = pcall(C_LFGList.GetLfgCategoryInfo, c)
            local nm = okI and type(info) == "table" and info.name
            if type(nm) == "string" and not Secret(nm) and (nm:find("던전", 1, true) or nm:find("Dungeon", 1, true)) then cid = c; break end
        end
    end
    -- 던전 분류에 없으면 (공격대 · 10명) 모든 분류에서
    for _, c in ipairs(cid and { cid } or (okC and type(cats) == "table" and cats or {})) do
        local okA, acts = pcall(C_LFGList.GetAvailableActivities, c)
        if okA and type(acts) == "table" then for _, a in ipairs(acts) do if KeyOfAct(a) == key then return a, c end end end
    end
    if cid and okC and type(cats) == "table" then
        for _, c in ipairs(cats) do
            local okA, acts = pcall(C_LFGList.GetAvailableActivities, c)
            if okA and type(acts) == "table" then for _, a in ipairs(acts) do if KeyOfAct(a) == key then return a, c end end end
        end
    end
end
function R.Active()
    if not (C_LFGList and C_LFGList.HasActiveEntryInfo) then return false end
    local ok, v = pcall(C_LFGList.HasActiveEntryInfo)
    return ok and v == true
end
-- 블리자드 목록에 내 역할 (안 정하면 게임이 "공격"으로 올려요) · 허브 "내 역할" / 장비로 고른 역할
function R.SetRoles(force)
    local r = force or MyRole()
    local t, h, d = r == "T", r == "H", r == "D"
    if C_LFGList and C_LFGList.SetRoles then
        pcall(C_LFGList.SetRoles, { tank = t, healer = h, dps = d })
    end
    -- 새 게임은 파티 찾기 역할을 여기에 저장해요 (lfgSelectedRoles)
    if SetLFGRoles then
        local okL, leader = pcall(GetLFGRoles); if not okL then leader = false end
        pcall(SetLFGRoles, leader and true or false, t, h, d)
    end
    -- 게임 등록 창의 역할 체크도 같이 맞춰요: 등록이 바뀔 때 그 창이 자기 체크 상태로 역할을 다시 저장해서, 안 맞추면 예전 역할로 덮여요
    local LF = _G.LFGListingFrame
    local SB = type(LF) == "table" and LF.SoloRoleButtons
    if type(SB) == "table" then
        for k, on in pairs({ Tank = t, Healer = h, DPS = d }) do
            local cb = type(SB[k]) == "table" and SB[k].CheckButton
            if cb and cb.SetChecked then pcall(cb.SetChecked, cb, on) end
        end
        if LF.SaveSoloRoles then pcall(LF.SaveSoloRoles, LF) end
    end
end
function R.ListBlizz(key, text)
    local aid = R.ActOf(key)
    if not aid then P(L("블리자드 목록에서 이 던전을 못 찾았어요 · 등록 창을 열게요")); R.OpenBlizz(key, text); return end
    local fn = R.Active() and C_LFGList.UpdateListing or C_LFGList.CreateListing
    if not fn then R.OpenBlizz(key, text); return end
    R.SetRoles()
    -- 판마다 받는 모양이 달라요: { activityIDs = {...} } 또는 {...}
    local ok, res = pcall(fn, { activityIDs = { aid } })
    if not ok or res == false then ok, res = pcall(fn, { aid }) end
    C_Timer.After(1.2, function()
        if R.Active() then
            if DB().my then DB().my.blz = true end
            P(L("블리자드 파티 찾기에도 올렸어요"))
            Refresh()
        else
            P(L("블리자드 목록에 바로 올리지 못했어요 · 등록 창을 열게요"))
            R.OpenBlizz(key, text)
        end
    end)
end
-- 혼자 등록 (「파티 구해요」): 내 역할로 블리자드 목록에 · 던전 여러 개 (판이 안 받으면 첫 던전만)
function R.SoloList(keys, role, chanText)
    if IsInGroup() then P(L("파티 중에는 혼자 등록을 못 해요 · [파티원 구해요]를 써 주세요")) return end
    local aids, names = {}, {}
    for _, k in ipairs(keys) do
        local a = R.ActOf(k)
        if a then aids[#aids + 1] = a; names[#names + 1] = R.ShortD(k) end
    end
    if #aids == 0 then
        P(L("블리자드 목록에서 이 던전을 못 찾았어요 · 등록 창을 열게요")); R.OpenBlizz(keys[1], chanText or ""); return
    end
    local fn = R.Active() and C_LFGList.UpdateListing or C_LFGList.CreateListing
    if not fn then R.OpenBlizz(keys[1], chanText or ""); return end
    R.SetRoles(role)
    local desc = R.SoloDesc()
    -- 블리자드 목록의 「추가 설명」은 애드온이 못 넣어요 (게임 창에 직접 친 글만 받아요)
    --   (A안 시험) 빌려 온 진짜 칸에 글이 있으면: 게임 등록 창 방식 그대로 등록해 봐요
    local dbg = {}
    local LF = _G.LFGListingFrame
    local typed = R.rboxOn and R.rbox and (R.rbox:GetText() or "") or ""
    if typed ~= "" and type(LF) == "table" and LF.CreateOrUpdateListing then
        local _, cid = R.ActOf(keys[1])
        if cid and LF.SetCategorySelection then dbg[#dbg + 1] = "cat=" .. tostring(pcall(LF.SetCategorySelection, LF, cid)) end
        if LF.ClearActivities then dbg[#dbg + 1] = "clr=" .. tostring(pcall(LF.ClearActivities, LF)) end
        if LF.SetActivity then for _, a in ipairs(aids) do dbg[#dbg + 1] = "act=" .. tostring(pcall(LF.SetActivity, LF, a, true)) end end
        dbg[#dbg + 1] = "post=" .. tostring(pcall(LF.CreateOrUpdateListing, LF))
    end
    local ok, res = true, true
    if not (C_LFGList.HasActiveEntryInfo and C_LFGList.HasActiveEntryInfo() and typed ~= "") or fn == C_LFGList.UpdateListing then
        ok, res = pcall(fn, { activityIDs = aids })
        dbg[#dbg + 1] = "own=" .. tostring(ok) .. "/" .. tostring(res)
    end
    if not ok or res == false then ok, res = pcall(fn, aids) end
    local onlyFirst = false
    if (not ok or res == false) and #aids > 1 then
        onlyFirst = true
        ok, res = pcall(fn, { activityIDs = { aids[1] } })
        if not ok or res == false then pcall(fn, { aids[1] }) end
    end
    if chanText and chanText ~= "" then
        local id = R.Channel()
        local last = DB().soloChanT or 0
        if not id then P(L("파티찾기 채널에 들어가 있지 않아요 · 채팅창에서 /join 파티찾기"))
        elseif time() - last < 120 then P((L("도배 방지로 %d초 뒤에 다시 올릴 수 있어요")):format(120 - (time() - last)))
        else
            local say = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
            if pcall(say, R.Cut(chanText, 250), "CHANNEL", nil, id) then DB().soloChanT = time() end
        end
    end
    C_Timer.After(1.2, function()
        if R.Active() then
            DB().solo = { keys = keys, role = role, t = time() }
            DB().roleDbg, DB().roleLog, DB().whoDbg = nil, nil, nil   -- 예전 점검 기록 치우기
            P((L("블리자드 목록에 혼자 등록했어요 · %s")):format(onlyFirst and names[1] or table.concat(names, " · ")))
            if onlyFirst then P(L("이 게임판은 한 번에 던전 하나만 등록돼요 · 첫 던전만 올렸어요")) end
            DB().cmtDbg = nil
            if desc ~= "" and not R.rboxOn and not (chanText and chanText ~= "") then P(L("붙일 말은 채널 글에만 실려요 · 「채널에도 한 줄 올리기」를 켜면 같이 올라가요")) end
        else
            P(L("블리자드 목록에 바로 올리지 못했어요 · 등록 창을 열게요"))
            R.OpenBlizz(keys[1], chanText or "")
        end
        Refresh(); PaintRight()
    end)
end
function R.SoloDrop(quiet)
    DB().solo = nil
    -- quiet = 단추가 아니라 게임 사건(파티 들어감)으로 불렸을 때: 목록 내리기는 단추를 누른 순간에만 게임이 허락해요 (아니면 「차단」 오류)
    if not quiet and R.Active() and C_LFGList.RemoveListing then
        pcall(C_LFGList.RemoveListing)
        if not quiet then C_Timer.After(1, function() if R.Active() then P(L("블리자드 목록은 게임 파티 찾기 창에서 [목록에서 내리기]를 눌러 주세요")) end end) end
    end
    Refresh(); PaintRight()
end
-- 혼자 등록 설명: 고른 칩 + 더 쓸 말 (「퀘팟 · 초행 · 쪽지퀘 같이 하실 분」)
function R.SoloChips()
    local d = DB()
    if not d.soloChips then d.soloChips = { "퀘팟", "초행", "주특", "풀팟만" } end
    return d.soloChips
end
function R.SoloDesc()
    -- 진짜 설명 칸을 쓰는 중이면 거기 친 글이 곧 설명이에요 (채널 글에도 같은 글)
    if R.rboxOn and R.rbox then return ((R.rbox:GetText() or ""):gsub("[\r\n]+", " "):gsub("^%s+", ""):gsub("%s+$", "")) end
    local parts = {}
    for _, w in ipairs(R.SoloChips()) do if M.soloChip and M.soloChip[w] then parts[#parts + 1] = w end end
    local memo = (DB().soloMemo or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if memo ~= "" then parts[#parts + 1] = memo end
    return table.concat(parts, " · ")
end
-- (A안 시험) 게임 등록 창의 진짜 「추가 설명」 칸: 사람이 직접 친 글만 게임이 받아서, 그 칸을 르엘 화면에 빌려 와요
function R.RealBox()
    if R.rbox ~= nil then return R.rbox or nil end
    R.rbox = false
    local LF = _G.LFGListingFrame
    local function IsEB(o) return type(o) == "table" and o.GetObjectType and select(2, pcall(o.GetObjectType, o)) == "EditBox" end
    local best, bestPath
    local function Scan(t, depth, path)
        if type(t) ~= "table" or depth > 5 then return end
        for k, v in pairs(t) do
            if type(k) == "string" and type(v) == "table" and k ~= "parent" and k ~= "owner" then
                local pth = path .. "." .. k
                if IsEB(v) then
                    local hit = pth:find("omment") or pth:find("escription")
                    if hit or not best then best, bestPath = v, pth; if hit then return true end end
                elseif v.GetObjectType and depth < 5 then
                    if Scan(v, depth + 1, pth) then return true end
                end
            end
        end
    end
    if type(LF) == "table" then Scan(LF, 1, "LF") end
    if best then R.rbox, R.rboxPath = best, bestPath end
    return R.rbox or nil
end
function R.RealBoxBorrow(host)
    local eb = R.RealBox()
    if not eb or R.rboxOn then return eb end
    -- 글 칸이 스크롤 틀(InputScrollFrame) 안에 있으면 그 틀째로 옮겨요 (글 칸만 떼면 게임 코드가 오류를 내요)
    local mv = eb
    local par = eb:GetParent()
    if par and par.GetScrollChild and select(2, pcall(par.GetScrollChild, par)) == eb then mv = par end
    local o = { f = mv, parent = mv:GetParent(), w = mv:GetWidth(), h = mv:GetHeight(), pts = {}, ew = eb:GetWidth() }
    for i = 1, mv:GetNumPoints() do o.pts[i] = { mv:GetPoint(i) } end
    R.rboxOrig = o
    mv:SetParent(host); mv:ClearAllPoints()
    mv:SetPoint("TOPLEFT", host, "TOPLEFT", 8, -8); mv:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -8, 8)
    mv:SetFrameLevel(host:GetFrameLevel() + 2); mv:Show()
    if mv ~= eb then pcall(eb.SetWidth, eb, math.max(60, (host:GetWidth() or 260) - 24)) end
    R.rboxOn = true
    return eb
end
function R.RealBoxReturn()
    local o = R.rboxOrig
    if not (o and R.rboxOn) then return end
    R.rboxOn = false
    local mv = o.f
    mv:SetParent(o.parent); mv:ClearAllPoints()
    for _, pt in ipairs(o.pts) do pcall(mv.SetPoint, mv, unpack(pt)) end
    if o.w and o.w > 0 then mv:SetSize(o.w, o.h) end
    if mv ~= R.rbox and o.ew and o.ew > 0 then pcall(R.rbox.SetWidth, R.rbox, o.ew) end
end
function R.SoloText()
    local names = {}
    for _, k in ipairs(M.soloKeys or {}) do names[#names + 1] = R.ShortD(k) end
    local r = M.soloRole or MyRole()
    return L(r == "T" and "탱커" or r == "H" and "힐러" or "딜러") .. " " .. table.concat(names, " · ") .. " " .. L("갑니다") .. ((R.SoloDesc() ~= "") and (" " .. R.SoloDesc()) or "") .. " " .. L("귓주세요")
end
function R.Post()
    local d = DB()
    local my = d.my
    if my and time() - my.t < 120 then P((L("도배 방지로 %d초 뒤에 다시 올릴 수 있어요")):format(120 - (time() - my.t))) return end
    local text = R.Cut((M.prev:GetText() or ""):gsub("[\r\n]+", " "), 250)
    if text == "" then return end
    local id = R.Channel()
    if not id then P(L("파티찾기 채널에 들어가 있지 않아요 · 채팅창에서 /join 파티찾기")) return end
    local fn = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    local ok = pcall(fn, text, "CHANNEL", nil, id)
    if not ok then P(L("채널에 올리지 못했어요")) return end
    d.my = { key = M.key or sel, text = text, t = time(), wh = 0, cnt = { T = M.cnt.T, H = M.cnt.H, D = M.cnt.D }, sunip = M.sunip }
    if d.blzToo then R.ListBlizz(d.my.key, text) end
    Refresh(); PaintRight()
end
function R.Repost()
    local my = DB().my
    if not my then return end
    if time() - my.t < 120 then P((L("도배 방지로 %d초 뒤에 다시 올릴 수 있어요")):format(120 - (time() - my.t))) return end
    local id = R.Channel()
    if not id then P(L("파티찾기 채널에 들어가 있지 않아요 · 채팅창에서 /join 파티찾기")) return end
    local fn = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if pcall(fn, my.text, "CHANNEL", nil, id) then my.t = time(); Refresh() end
end
function R.Drop(auto)
    local my = DB().my
    DB().my = nil
    -- auto = 게임 사건으로 불렸을 때: 블리자드 목록은 못 내려요 (단추를 누른 순간에만 허락) → 남아 있으면 알려만 줘요
    if auto and my and my.blz then
        C_Timer.After(2, function() if R.Active() then P(L("블리자드 목록은 게임 파티 찾기 창에서 [목록에서 내리기]를 눌러 주세요")) end end)
    elseif my and my.blz and R.Active() and C_LFGList.RemoveListing then
        pcall(C_LFGList.RemoveListing)
        C_Timer.After(1, function() if R.Active() then P(L("블리자드 목록은 게임 파티 찾기 창에서 [목록에서 내리기]를 눌러 주세요")) end end)
    end
    Refresh(); PaintRight()
end
function R.Counter(parent, r, y)
    local row = CreateFrame("Frame", nil, parent); row:SetHeight(34)
    row:SetPoint("TOPLEFT", 14, y); row:SetPoint("TOPRIGHT", -14, y)
    Under(row, 0.1)
    local ic = row:CreateTexture(nil, "ARTWORK"); ic:SetSize(15, 15); ic:SetPoint("LEFT", 2, 0)
    local ok = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(C.atlas[r]) and pcall(ic.SetAtlas, ic, C.atlas[r])
    if not ok then ic:Hide() end
    local col = C.role[r]
    local t = Font(row, 12, col); t:SetPoint("LEFT", ok and 23 or 2, 0); t:SetText(L(r == "T" and "탱커" or r == "H" and "힐러" or "딜러"))
    local plus = OBtn(row, 22); plus:Label("+"); plus:SetWidth(24); plus:SetPoint("RIGHT", 0, 0)
    local num = Font(row, 13); num:SetPoint("RIGHT", plus, "LEFT", -8, 0); num:SetWidth(16)
    local minus = OBtn(row, 22); minus.base = C.tx3; minus:Hot(false); minus:Label("-"); minus:SetWidth(24); minus:SetPoint("RIGHT", num, "LEFT", -8, 0)
    plus:SetScript("OnClick", function() M.cnt[r] = math.min(4, (M.cnt[r] or 0) + 1); R.Refill(); PaintRight() end)
    minus:SetScript("OnClick", function() M.cnt[r] = math.max(0, (M.cnt[r] or 0) - 1); R.Refill(); PaintRight() end)
    row.num = num
    return row
end
-- 붙일 말 칩: 기본 퀘팟 · 주특입 · 선입 · 내가 더하고 지울 수 있어요 (오른쪽 클릭 = 지우기)
function R.Chips()
    local d = DB()
    if not d.chips then d.chips = { "퀘팟", "주특입", "선입" } end
    return d.chips
end
function R.Chip(i)
    local b = M.chipBtns[i]
    if b then return b end
    b = CreateFrame("Button", nil, M.chipBox); b:SetHeight(26)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.u = Rule(b, 1); b.u:SetHeight(1); b.u:SetPoint("BOTTOMLEFT", 2, 3); b.u:SetPoint("BOTTOMRIGHT", -2, 3)
    b.t = Font(b, 12); b.t:SetPoint("CENTER")
    b:SetScript("OnEnter", function(self)
        if self.word then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.word, 1, 1, 1); GameTooltip:AddLine(L("누르면 글에 붙어요 · 오른쪽 클릭 = 지우기"), 0.8, 0.75, 0.73); GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    M.chipBtns[i] = b
    return b
end
function R.PaintChips()
    local list = R.Chips()
    for _, b in ipairs(M.chipBtns) do b:Hide() end
    local maxW = CW - 28
    local x, y, n = 0, 0, 0
    local function place(b, w)
        if x > 0 and x + w > maxW then x = 0; y = y + 31 end
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", M.chipBox, "TOPLEFT", x, -y); b:SetWidth(w); b:Show()
        x = x + w + 10
    end
    for _, word in ipairs(list) do
        n = n + 1
        local b = R.Chip(n)
        b.word = word
        local on = M.pick[word]
        b.t:SetText(word)
        b.u:SetShown(on and true or false)
        local fg = on and C.acc or C.tx2
        b.t:SetTextColor(fg[1], fg[2], fg[3])
        b:SetScript("OnClick", function(_, btn)
            if btn == "RightButton" then
                for k = #list, 1, -1 do if list[k] == word then table.remove(list, k) end end
                M.pick[word] = nil
            else M.pick[word] = not M.pick[word] or nil end
            M.sunip = M.pick["선입"] and true or false
            R.Refill(); PaintRight()
        end)
        place(b, math.floor((b.t:GetStringWidth() or 30) + 8))
    end
    -- [+ 추가] 또는 입력 칸
    n = n + 1
    local add = R.Chip(n)
    add.word = nil
    add.t:SetText("+ " .. L("추가")); add.t:SetTextColor(C.tx3[1], C.tx3[2], C.tx3[3])
    add.u:Hide()
    add:SetScript("OnClick", function() M.adding = true; PaintRight(); M.addBox:SetFocus() end)
    if M.adding then
        add:Hide()
        if x > 0 and x + 130 > maxW then x = 0; y = y + 31 end
        M.addBox:ClearAllPoints(); M.addBox:SetPoint("TOPLEFT", M.chipBox, "TOPLEFT", x, -y); M.addBox:Show()
    else
        M.addBox:Hide()
        place(add, math.floor((add.t:GetStringWidth() or 30) + 8))
    end
    M.chipBox:SetHeight(y + 26)
end
function R.DefaultCnt()
    local role = MyRole()
    local c = { T = 1, H = 1, D = 3 }
    c[role] = math.max(0, c[role] - 1)
    -- 파티에 있는 사람 수만큼 딜러부터 빼요
    local extra = R.GroupN() - 1
    for _, r in ipairs({ "D", "H", "T" }) do while extra > 0 and c[r] > 0 do c[r] = c[r] - 1; extra = extra - 1 end end
    return c
end

local function BuildChat()
    M = CreateFrame("Frame", "LeelUI_LFGChat", F)
    M:SetPoint("TOPRIGHT", F, "TOPRIGHT", -1, -1); M:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -1, 1); M:SetWidth(CW)
    M:SetFrameLevel(F:GetFrameLevel() + 10)
    M:EnableMouse(true)
    local vl = M:CreateTexture(nil, "ARTWORK"); vl:SetTexture(ns.WHITE); vl:SetWidth(1); vl:SetPoint("TOPLEFT"); vl:SetPoint("BOTTOMLEFT"); vl:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.15)
    -- 큰 탭 [대화 | 모집 글] · 닫기
    M.mt = {}
    for i, lab in ipairs({ "대화", "모집 글" }) do
        local b = CreateFrame("Button", nil, M); b:SetHeight(26)
        b.t = Font(b, 12.5, C.tx3); b.t:SetPoint("TOPLEFT", 0, -3); b.t:SetText(L(lab))
        b.u = b:CreateTexture(nil, "ARTWORK"); b.u:SetTexture(ns.WHITE); b.u:SetHeight(1); b.u:SetPoint("BOTTOMLEFT"); b.u:SetPoint("BOTTOMRIGHT"); b.u:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 1)
        b.mode = i == 1 and "chat" or "post"
        b:SetScript("OnClick", function(self) M.mode = self.mode; PaintRight() end)
        M.mt[i] = b
    end
    M.mt[1]:SetPoint("TOPLEFT", 16, -13)
    M.mt[2]:SetPoint("LEFT", M.mt[1], "RIGHT", 18, 0)
    local x = TextBtn(M, "×", 16, C.tx3); x:SetPoint("TOPRIGHT", -10, -10)
    x:SetScript("OnClick", function() if M.hosted then M:Hide() else F:Hide() end end)
    -- 내려놓기: 보드를 접고 화면 위 작은 알약으로 (모집 글이 있을 때만 보여요)
    local dn = TextBtn(M, L("내려놓기"), 11, C.tx3); dn:SetPoint("RIGHT", x, "LEFT", -6, 0)
    dn:SetScript("OnClick", function() if M.hosted then if ns.DungeonClose then ns.DungeonClose() end else F:Hide() end end)
    dn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(L("내려놓기"), 1, 1, 1)
        GameTooltip:AddLine(L("모집은 그대로 두고 보드만 접어요 · 화면 위 알약에서 인원 · 시간 · 귓속말을 봐요"), 0.8, 0.75, 0.73, true)
        GameTooltip:Show()
    end)
    dn:HookScript("OnLeave", function() GameTooltip:Hide() end)
    M.down = dn
    -- 대화 쪽 (A안: 왼쪽 동그라미 기둥 + 채팅앱 말풍선)
    local ch = CreateFrame("Frame", nil, M); ch:SetPoint("TOPLEFT", 0, -40); ch:SetPoint("BOTTOMRIGHT")
    M.chat = ch
    M.tabs = {}; M.seen = {}; M.avs = {}; M.bubs = {}; M.quick = {}
    local RAIL = 52
    M.rail = CreateFrame("Frame", nil, ch); M.rail:SetPoint("TOPLEFT", 0, -43); M.rail:SetPoint("BOTTOMLEFT", 0, 1); M.rail:SetWidth(RAIL)
    local rb = M.rail:CreateTexture(nil, "ARTWORK"); rb:SetTexture(ns.WHITE); rb:SetWidth(1); rb:SetPoint("TOPRIGHT"); rb:SetPoint("BOTTOMRIGHT"); rb:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.12)
    local mn = CreateFrame("Frame", nil, ch); mn:SetPoint("TOPLEFT", RAIL, -43); mn:SetPoint("BOTTOMRIGHT")
    M.main = mn
    M.head = CreateFrame("Frame", nil, ch); M.head:SetPoint("TOPLEFT"); M.head:SetPoint("TOPRIGHT"); M.head:SetHeight(42)
    M.who = Font(M.head, 13, C.tx); M.who:SetPoint("TOPLEFT", 16, -16); M.who:SetJustifyH("LEFT"); M.who:SetWordWrap(false)
    M.sub = Font(M.head, 10.5, C.tx3); M.sub:SetPoint("LEFT", M.who, "RIGHT", 7, 0); M.sub:SetWordWrap(false)
    M.inv = OBtn(M.head, 26); M.inv:Label(L("초대")); M.inv:SetPoint("TOPRIGHT", -14, -12)
    M.inv:SetScript("OnClick", function()
        local p = PostOf(chatWith)
        Invite(p and p.full or chatWith)
    end)
    local hl = ch:CreateTexture(nil, "ARTWORK"); hl:SetTexture(ns.WHITE); hl:SetHeight(1); hl:SetPoint("TOPLEFT", 0, -42); hl:SetPoint("TOPRIGHT", 0, -42); hl:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.12)
    M.hl = hl
    M.msgs = CreateFrame("Frame", nil, mn); M.msgs:SetPoint("TOPLEFT", 10, -8); M.msgs:SetPoint("BOTTOMRIGHT", -10, 88); M.msgs:SetClipsChildren(true)
    -- W2: 대화창 맨 위 「이 글에 귓말 중」 카드 (이름 · 던전 · 인원 · 글 · [신청])
    local cd = CreateFrame("Frame", nil, mn); cd:SetPoint("TOPLEFT", 8, -6); cd:SetPoint("TOPRIGHT", -8, -6); cd:SetHeight(92)
    cd.bg = cd:CreateTexture(nil, "BACKGROUND"); cd.bg:SetTexture(ns.WHITE); cd.bg:SetAllPoints(); cd.bg:SetVertexColor(C.raise[1], C.raise[2], C.raise[3], 1)
    cd.ln = {}
    for i = 1, 4 do cd.ln[i] = cd:CreateTexture(nil, "BORDER"); cd.ln[i]:SetTexture(ns.WHITE); cd.ln[i]:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.6) end
    cd.ln[1]:SetPoint("TOPLEFT"); cd.ln[1]:SetPoint("TOPRIGHT"); cd.ln[1]:SetHeight(1)
    cd.ln[2]:SetPoint("BOTTOMLEFT"); cd.ln[2]:SetPoint("BOTTOMRIGHT"); cd.ln[2]:SetHeight(1)
    cd.ln[3]:SetPoint("TOPLEFT"); cd.ln[3]:SetPoint("BOTTOMLEFT"); cd.ln[3]:SetWidth(1)
    cd.ln[4]:SetPoint("TOPRIGHT"); cd.ln[4]:SetPoint("BOTTOMRIGHT"); cd.ln[4]:SetWidth(1)
    cd.h = Font(cd, 10.5, C.acc); cd.h:SetPoint("TOPLEFT", 8, -6); cd.h:SetText(L("이 글에 귓말 중"))
    cd.src = Font(cd, 10.5, C.tx3); cd.src:SetPoint("TOPRIGHT", -8, -6); cd.src:SetJustifyH("RIGHT")
    cd.nm = Font(cd, 12.5, C.tx); cd.nm:SetPoint("TOPLEFT", 8, -22); cd.nm:SetWordWrap(false); cd.nm:SetJustifyH("LEFT")
    cd.dn = Font(cd, 11, C.tx2); cd.dn:SetPoint("LEFT", cd.nm, "RIGHT", 6, 0); cd.dn:SetWordWrap(false)
    cd.dots = {}
    for k = 1, 5 do local d = cd:CreateTexture(nil, "ARTWORK"); d:SetTexture(MEDIA .. "circle"); d:SetSize(8, 8); cd.dots[k] = d end
    cd.tx = Font(cd, 11.5, C.tx); cd.tx:SetPoint("TOPLEFT", 8, -40); cd.tx:SetPoint("RIGHT", cd, "RIGHT", -8, 0)
    cd.tx:SetJustifyH("LEFT"); cd.tx:SetWordWrap(true); if cd.tx.SetMaxLines then cd.tx:SetMaxLines(2) end
    cd.ap = OBtn(cd, 22); cd.ap:Label(L("신청")); cd.ap:SetWidth(54); cd.ap:SetPoint("BOTTOMLEFT", 6, 5)
    cd.go = OBtn(cd, 22); cd.go:Label(L("목록에서 보기")); cd.go:SetWidth(96); cd.go:SetPoint("LEFT", cd.ap, "RIGHT", 6, 0)
    cd.inv = OBtn(cd, 22); cd.inv:Label(L("초대")); cd.inv:SetWidth(50); cd.inv:SetPoint("BOTTOMRIGHT", -6, 5)
    cd.inv:SetScript("OnClick", function() local p = PostOf(chatWith); Invite(p and p.full or chatWith) end)
    cd:Hide()
    M.card = cd
    -- 빠른 답장 = 입력칸 위 작은 칩 한 줄
    for i = 1, 3 do
        local b = CreateFrame("Button", nil, mn); b:SetHeight(26)
        b.edge = Rect(b, 12, C.edge, 0.18, "ARTWORK", 0)
        b.fill = RR2(b, 11, C.left, "ARTWORK", 1, 1)
        b.t = Font(b, 11.5, C.tx2); b.t:SetPoint("CENTER")
        b:SetScript("OnEnter", function(self) self.edge:SetColor(C.acc, 1); self.t:SetTextColor(C.tx[1], C.tx[2], C.tx[3]) end)
        b:SetScript("OnLeave", function(self) self.edge:SetColor(C.edge, 0.18); self.t:SetTextColor(C.tx2[1], C.tx2[2], C.tx2[3]) end)
        M.quick[i] = b
    end
    -- 입력 (둥근 칸) + 보내기 동그라미
    local function SendNow()
        local tx = (M.eb:GetText() or ""):gsub("\n", ""); M.eb:SetText("")
        local p = PostOf(chatWith)
        local n = p and p.full or chatWith
        if n and tx and tx ~= "" then Whisper(tx, n) end
    end
    -- 입력칸: 여러 줄로 늘어나요 (긴 말도 앞이 안 잘리게) · 금색 테두리로 "여기가 쓰는 곳" 이 보이게
    local eb = CreateFrame("EditBox", nil, mn); eb:SetPoint("BOTTOMLEFT", 10, 12); eb:SetPoint("BOTTOMRIGHT", -50, 12); eb:SetHeight(34)
    eb:SetMultiLine(true); eb:SetAutoFocus(false); eb:SetFont(ns.FONT, 13, ""); eb:SetTextInsets(14, 12, 9, 8); eb:SetMaxLetters(240)
    eb:SetFrameLevel(mn:GetFrameLevel() + 30)
    local ebd = CreateFrame("Frame", nil, mn); ebd:SetPoint("TOPLEFT", eb, "TOPLEFT", -1, 1); ebd:SetPoint("BOTTOMRIGHT", eb, "BOTTOMRIGHT", 1, -1)
    ebd:SetFrameLevel(mn:GetFrameLevel() + 29)
    eb.edge = Rect(ebd, 12, C.acc, 0.45)
    Rect(eb, 11, { 0.03, 0.025, 0.025 }, 1)
    eb.ph = Font(eb, 12, C.tx3); eb.ph:SetPoint("LEFT", 14, 0); eb.ph:SetText(L("여기에 쓰고 Enter"))
    eb.m = eb:CreateFontString(nil, "OVERLAY"); eb.m:SetFont(ns.FONT, 13, ""); eb.m:SetJustifyH("LEFT"); eb.m:SetWordWrap(true); eb.m:Hide()
    eb:SetScript("OnTextChanged", function(self)
        local tx = self:GetText()
        -- 여러 줄 칸이라 Enter 줄바꿈이 끼어들 수 있어요 → 빼요
        if tx:find("\n") then self:SetText((tx:gsub("\n", ""))); return end
        self.ph:SetShown(tx == "")
        self.m:SetWidth(math.max(40, self:GetWidth() - 26)); self.m:SetText(tx ~= "" and tx or " ")
        self:SetHeight(math.max(34, math.min(86, math.floor((self.m:GetStringHeight() or 14) + 19))))
    end)
    eb:SetScript("OnEditFocusGained", function(self) self.edge:SetColor(C.acc, 1) end)
    eb:SetScript("OnEditFocusLost", function(self) self.edge:SetColor(C.acc, 0.45) end)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function(self) SendNow(); self:ClearFocus() end)
    M.eb = eb
    local sd = CreateFrame("Button", nil, mn); sd:SetSize(34, 34); sd:SetPoint("BOTTOMRIGHT", -10, 12)
    Rect(sd, 17, C.acc, 1)
    sd.ic = sd:CreateTexture(nil, "OVERLAY"); sd.ic:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow"); sd.ic:SetSize(16, 16); sd.ic:SetPoint("CENTER", 1, 0)
    sd.ic:SetDesaturated(true); sd.ic:SetVertexColor(C.ink[1], C.ink[2], C.ink[3], 1)
    sd:SetScript("OnClick", SendNow)
    M.empty = Font(ch, 12, C.tx3); M.empty:SetPoint("CENTER", 0, 20); M.empty:SetWidth(CW - 60)
    M.empty:SetText(L("글 줄의 [귓속말]을 누르면\n여기서 바로 대화해요"))
    -- 모집 글 쪽
    -- [파티원 구해요 | 파티 구해요 (혼자)]
    local seg = CreateFrame("Frame", nil, M); seg:SetHeight(26); seg:SetPoint("TOPLEFT", 14, -46); seg:SetPoint("TOPRIGHT", -14, -46)
    M.seg = seg; seg.b = {}
    for i, v in ipairs({ { "party", "파티원 구해요" }, { "solo", "파티 구해요 (혼자)" } }) do
        local b = CreateFrame("Button", nil, seg); b:SetHeight(26)
        b:SetPoint(i == 1 and "LEFT" or "RIGHT", seg, i == 1 and "LEFT" or "RIGHT", 0, 0); b:SetPoint(i == 1 and "RIGHT" or "LEFT", seg, "CENTER", i == 1 and -2 or 2, 0)
        b.edge = Rect(b, 6, C.acc, 1, "ARTWORK", 0)
        b.fill = RR2(b, 5, C.bg, "ARTWORK", 1, 1)
        b.t = Font(b, 12, C.acc); b.t:SetPoint("CENTER"); b.t:SetText(L(v[2]))
        b.kind = v[1]
        b:SetScript("OnClick", function() M.postKind = v[1]; PaintRight() end)
        seg.b[i] = b
    end
    -- 혼자 등록 칸
    local so = CreateFrame("Frame", nil, M); so:SetPoint("TOPLEFT", 0, -76); so:SetPoint("BOTTOMRIGHT"); so:Hide()
    M.solo = so
    local sl1 = Font(so, 11, C.tx3); sl1:SetPoint("TOPLEFT", 16, -12); sl1:SetText(L("내 역할"))
    so.rb = {}
    for i, r in ipairs({ "T", "H", "D" }) do
        local b = CreateFrame("Button", nil, so); b:SetHeight(30)
        b.edge = Rect(b, 6, C.acc, 1, "ARTWORK", 0)
        b.fill = RR2(b, 5, C.bg, "ARTWORK", 1, 1)
        b.t = Font(b, 12, C.tx2); b.t:SetPoint("CENTER"); b.t:SetText(L(r == "T" and "탱커" or r == "H" and "힐러" or "딜러"))
        b.r = r
        b:SetScript("OnClick", function(self)
            if self.off then P(L("내 직업은 이 역할로 등록할 수 없어요")) return end
            M.soloRole = r
            R.SetRoles(r); M.soloRoleSent = r   -- 역할은 고를 때 바로 게임에 보내요 (등록 직전에 보내면 예전 역할로 올라가요)
            PaintRight()
        end)
        b:SetScript("OnEnter", function(self) if self.off then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(L("내 직업은 이 역할로 등록할 수 없어요"), 1, 1, 1); GameTooltip:Show() end end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        so.rb[i] = b
    end
    so.rb[1]:SetPoint("TOPLEFT", 14, -30); so.rb[1]:SetPoint("RIGHT", so, "LEFT", (CW - 28) / 3 + 10, 0)
    so.rb[3]:SetPoint("TOPRIGHT", -14, -30); so.rb[3]:SetPoint("LEFT", so, "RIGHT", -((CW - 28) / 3 + 10), 0)
    so.rb[2]:SetPoint("TOPLEFT", so.rb[1], "TOPRIGHT", 6, 0); so.rb[2]:SetPoint("TOPRIGHT", so.rb[3], "TOPLEFT", -6, 0)
    local sl2 = Font(so, 11, C.tx3); sl2:SetPoint("TOPLEFT", 16, -74); sl2:SetText(L("갈 던전 (여러 개 돼요)"))
    so.lv = Font(so, 10.5, C.tx3); so.lv:SetPoint("TOPRIGHT", -16, -74)
    so.dl = {}
    for i = 1, 5 do
        local b = CreateFrame("Button", nil, so); b:SetHeight(26); b:SetPoint("TOPLEFT", 14, -90 - (i - 1) * 27); b:SetPoint("TOPRIGHT", -14, -90 - (i - 1) * 27)
        Under(b, 0.1)
        b.b = CreateFrame("Frame", nil, b); b.b:SetSize(16, 16); b.b:SetPoint("LEFT", 2, 0)
        b.bb = Rect(b.b, 4, C.acc, 1)
        b.v = b.b:CreateTexture(nil, "OVERLAY"); b.v:SetTexture("Interface\\Buttons\\UI-CheckBox-Check"); b.v:SetSize(16, 16); b.v:SetPoint("CENTER", 1, 0)
        b.v:SetDesaturated(true); b.v:SetVertexColor(C.ink[1], C.ink[2], C.ink[3], 1)
        b.t = Font(b, 12.5); b.t:SetPoint("LEFT", 26, 0)
        b.s = Font(b, 10.5, C.tx3); b.s:SetPoint("RIGHT", -2, 0)
        b:SetScript("OnClick", function(self)
            if not self.key then return end
            M.soloPick = M.soloPick or {}
            M.soloPick[self.key] = not M.soloPick[self.key]
            PaintRight()
        end)
        so.dl[i] = b
    end
    -- 붙일 말 칩 + 더 쓸 말 → 블리자드 목록 설명
    local sl3 = Font(so, 11, C.tx3); sl3:SetPoint("TOPLEFT", 16, -234); sl3:SetText(L("붙일 말"))
    local sl3b = Font(so, 10.5, C.tx3); sl3b:SetPoint("TOPRIGHT", -16, -234); sl3b:SetText(L("채널 글에 붙어요"))
    so.sl3, so.sl3b = sl3, sl3b
    -- (A안 시험) 게임의 진짜 설명 칸 자리
    local rh = CreateFrame("Frame", nil, so); rh:SetPoint("TOPLEFT", 14, -252); rh:SetPoint("TOPRIGHT", -14, -252); rh:SetHeight(70); rh:Hide()
    rh.edge = Rect(rh, 6, C.acc, 0.5, "BACKGROUND", 0)
    rh.fill = RR2(rh, 5, C.bg, "BACKGROUND", 1, 1)
    so.rh = rh
    so:HookScript("OnHide", function() R.RealBoxReturn() end)
    so.chips = {}
    for i = 1, 6 do
        local b = CreateFrame("Button", nil, so); b:SetHeight(24)
        b.edge = Rect(b, 12, C.acc, 1, "ARTWORK", 0)
        b.fill = RR2(b, 11, C.bg, "ARTWORK", 1, 1)
        b.t = Font(b, 11.5, C.tx2); b.t:SetPoint("CENTER")
        b:SetScript("OnClick", function(self)
            if not self.word then return end
            -- 진짜 설명 칸을 빌려 왔으면: 그 칸 글에 낱말을 넣고 빼요
            if R.rboxOn and R.rbox then
                local t = R.rbox:GetText() or ""
                local a, z = t:find(self.word, 1, true)
                if a then t = (t:sub(1, a - 1) .. t:sub(z + 1)):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
                else t = (t == "" and "" or (t .. " ")) .. self.word end
                R.rbox:SetText(t)
                PaintRight()
                return
            end
            M.soloChip = M.soloChip or {}
            M.soloChip[self.word] = not M.soloChip[self.word]
            PaintRight()
        end)
        so.chips[i] = b
    end
    local sl4 = Font(so, 11, C.tx3); sl4:SetPoint("TOPLEFT", 16, -286); sl4:SetText(L("더 쓸 말"))
    so.sl4 = sl4
    local sm = CreateFrame("EditBox", nil, so); sm:SetHeight(28); sm:SetPoint("TOPLEFT", 14, -300); sm:SetPoint("RIGHT", so, "RIGHT", -14, 0)
    sm:SetAutoFocus(false); sm:SetFont(ns.FONT, 13, ""); sm:SetTextInsets(2, 2, 0, 0); sm:SetMaxLetters(60)
    Under(sm, 0.25)
    sm.ph = Font(sm, 12, C.tx3); sm.ph:SetPoint("LEFT", 2, 0); sm.ph:SetText(L("예: 초행이에요 · 같이 가요"))
    sm:SetText(DB().soloMemo or ""); sm.ph:SetShown((DB().soloMemo or "") == "")
    sm:SetScript("OnTextChanged", function(self, user) self.ph:SetShown(self:GetText() == ""); if user then DB().soloMemo = self:GetText(); PaintRight() end end)
    sm:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    sm:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    so.memo = sm
    so.dv = Font(so, 11, C.tx); so.dv:SetPoint("TOPLEFT", 16, -336); so.dv:SetPoint("RIGHT", so, "RIGHT", -14, 0); so.dv:SetJustifyH("LEFT"); so.dv:SetWordWrap(false)
    local sck = CreateFrame("Button", nil, so); sck:SetSize(240, 22); sck:SetPoint("BOTTOMLEFT", 14, 84)
    sck.b = CreateFrame("Frame", nil, sck); sck.b:SetSize(18, 18); sck.b:SetPoint("LEFT")
    sck.bb = Rect(sck.b, 4, C.acc, 1)
    sck.v = sck.b:CreateTexture(nil, "OVERLAY"); sck.v:SetTexture("Interface\\Buttons\\UI-CheckBox-Check"); sck.v:SetSize(18, 18); sck.v:SetPoint("CENTER", 1, 0)
    sck.v:SetDesaturated(true); sck.v:SetVertexColor(C.ink[1], C.ink[2], C.ink[3], 1)
    sck.t = Font(sck, 12, C.tx2); sck.t:SetPoint("LEFT", 24, 0); sck.t:SetText(L("채널에도 한 줄 올리기"))
    sck:SetScript("OnClick", function() DB().soloChan = not DB().soloChan; PaintRight() end)
    so.ck = sck
    so.pv = Font(so, 11, C.tx3); so.pv:SetPoint("BOTTOMLEFT", 16, 60); so.pv:SetPoint("RIGHT", so, "RIGHT", -14, 0); so.pv:SetJustifyH("LEFT"); so.pv:SetWordWrap(false)
    local sgo = CreateFrame("Button", nil, so); sgo:SetHeight(38); sgo:SetPoint("BOTTOMLEFT", 14, 12); sgo:SetPoint("BOTTOMRIGHT", -14, 12)
    sgo.edge = Rect(sgo, 6, C.acc, 1, "ARTWORK", 0)
    sgo.fill = RR2(sgo, 5, C.bg, "ARTWORK", 1, 1)
    sgo.t = Font(sgo, 13, C.acc); sgo.t:SetPoint("CENTER")
    sgo:SetScript("OnClick", function()
        local cur = DB().solo
        if cur and R.Active() and cur.role == (M.soloRole or cur.role) then R.SoloDrop() return end
        if #(M.soloKeys or {}) == 0 then P(L("갈 던전을 하나 이상 골라 주세요")) return end
        R.SoloList(M.soloKeys, M.soloRole or MyRole(), DB().soloChan and R.SoloText() or nil)
    end)
    sgo:SetScript("OnEnter", function(self) self.over = true; PaintRight() end)
    sgo:SetScript("OnLeave", function(self) self.over = false; PaintRight() end)
    so.go = sgo
    local po = CreateFrame("Frame", nil, M); po:SetPoint("TOPLEFT", 0, -70); po:SetPoint("BOTTOMRIGHT")
    M.post = po
    M.cnt = R.DefaultCnt(); M.sunip = false
    local lab = Font(po, 11, C.tx3); lab:SetPoint("TOPLEFT", 16, -18); lab:SetText(L("던전"))
    M.dbox = CreateFrame("Frame", nil, po); M.dbox:SetHeight(32); M.dbox:SetPoint("TOPLEFT", 14, -34); M.dbox:SetPoint("TOPRIGHT", -14, -34)
    Under(M.dbox, 0.25)
    M.dname = Font(M.dbox, 12.5); M.dname:SetPoint("LEFT", 2, 0)
    M.dhint = Font(M.dbox, 10.5, C.tx3); M.dhint:SetPoint("RIGHT", -2, 0); M.dhint:SetText(L("왼쪽에서 고른 던전"))
    local lab2 = Font(po, 11, C.tx3); lab2:SetPoint("TOPLEFT", 16, -76); lab2:SetText(L("구하는 자리"))
    M.party = Font(po, 11, C.tx3); M.party:SetPoint("TOPRIGHT", -16, -76)
    M.rows = { T = R.Counter(po, "T", -92), H = R.Counter(po, "H", -130), D = R.Counter(po, "D", -168) }
    local lab3 = Font(po, 11, C.tx3); lab3:SetPoint("TOPLEFT", 16, -212); lab3:SetText(L("붙일 말"))
    local lab3b = Font(po, 10.5, C.tx3); lab3b:SetPoint("TOPRIGHT", -16, -212); lab3b:SetText(L("여러 개 골라도 돼요"))
    M.pick = {}; M.chipBtns = {}
    M.chipBox = CreateFrame("Frame", nil, po); M.chipBox:SetPoint("TOPLEFT", 14, -228); M.chipBox:SetPoint("TOPRIGHT", -14, -228); M.chipBox:SetHeight(26)
    local ab = CreateFrame("EditBox", nil, M.chipBox); ab:SetSize(130, 26)
    ab:SetAutoFocus(false); ab:SetFont(ns.FONT, 13, ""); ab:SetTextInsets(10, 10, 0, 0); ab:SetMaxLetters(12)
    Under(ab, 0.6); ab:SetTextInsets(2, 2, 0, 0)
    ab.ph = Font(ab, 11, C.tx3); ab.ph:SetPoint("LEFT", 2, 0); ab.ph:SetText(L("새 말 · Enter"))
    ab:SetScript("OnTextChanged", function(self) self.ph:SetShown(self:GetText() == "") end)
    ab:SetScript("OnEditFocusLost", function(self) if (self:GetText() or "") == "" and M.adding then M.adding = false; PaintRight() end end)
    ab:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus(); M.adding = false; PaintRight() end)
    ab:SetScript("OnEnterPressed", function(self)
        local w = (self:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        self:SetText(""); self:ClearFocus(); M.adding = false
        if w ~= "" then
            local list = R.Chips()
            local dup = false
            for _, x2 in ipairs(list) do if x2 == w then dup = true end end
            if not dup then list[#list + 1] = w end
            M.pick[w] = true
            R.Refill()
        end
        PaintRight()
    end)
    ab:Hide()
    M.addBox = ab
    local lab4 = Font(po, 11, C.tx3); lab4:SetPoint("TOPLEFT", M.chipBox, "BOTTOMLEFT", 2, -14); lab4:SetText(L("더 쓸 말"))
    local memo = CreateFrame("EditBox", nil, po); memo:SetHeight(32); memo:SetPoint("TOPLEFT", lab4, "BOTTOMLEFT", -2, -6); memo:SetPoint("RIGHT", po, "RIGHT", -14, 0)
    memo:SetAutoFocus(false); memo:SetFont(ns.FONT, 13, ""); memo:SetTextInsets(2, 2, 0, 0); memo:SetMaxLetters(60)
    Under(memo, 0.25)
    memo.ph = Font(memo, 12, C.tx3); memo.ph:SetPoint("LEFT", 2, 0); memo.ph:SetText(L("예: 초행 환영해요"))
    memo:SetScript("OnTextChanged", function(self) self.ph:SetShown(self:GetText() == ""); R.Refill() end)
    memo:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    memo:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    M.memo = memo
    local lab5 = Font(po, 11, C.tx3); lab5:SetPoint("TOPLEFT", memo, "BOTTOMLEFT", 2, -12); lab5:SetText(L("채널에 올라갈 글 (고쳐 써도 돼요)"))
    local pv = CreateFrame("EditBox", nil, po); pv:SetPoint("TOPLEFT", lab5, "BOTTOMLEFT", -2, -6); pv:SetPoint("RIGHT", po, "RIGHT", -14, 0); pv:SetHeight(64)
    pv:SetMultiLine(true); pv:SetAutoFocus(false); pv:SetFont(ns.FONT, 13, ""); pv:SetTextInsets(12, 8, 6, 6); pv:SetMaxLetters(120)
    local pvb = Rule(pv, 1); pvb:SetWidth(2); pvb:SetPoint("TOPLEFT"); pvb:SetPoint("BOTTOMLEFT")
    pv:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    pv:SetScript("OnTextChanged", function(self, user) if user then M.edited = true end end)
    M.prev = pv
    local reset = TextBtn(po, L("처음 문장으로"), 10.5, C.tx3); reset:SetPoint("RIGHT", po, "RIGHT", -12, 0); reset:SetPoint("TOP", lab5, "TOP", 0, 4)
    reset:SetScript("OnClick", function() M.edited = false; R.Refill() end)
    -- 블리자드도 (체크)
    local ck = CreateFrame("Button", nil, po); ck:SetSize(220, 22); ck:SetPoint("BOTTOMLEFT", 14, 58)
    ck.b = CreateFrame("Frame", nil, ck); ck.b:SetSize(18, 18); ck.b:SetPoint("LEFT")
    ck.bb = Rect(ck.b, 4, C.acc, 1)
    ck.v = ck.b:CreateTexture(nil, "OVERLAY"); ck.v:SetTexture("Interface\\Buttons\\UI-CheckBox-Check"); ck.v:SetSize(18, 18); ck.v:SetPoint("CENTER", 1, 0)
    ck.v:SetDesaturated(true); ck.v:SetVertexColor(C.ink[1], C.ink[2], C.ink[3], 1)
    ck.t = Font(ck, 12, C.tx2); ck.t:SetPoint("LEFT", 24, 0); ck.t:SetText(L("블리자드 목록에도 등록"))
    ck:SetScript("OnClick", function() DB().blzToo = not DB().blzToo; PaintRight() end)
    ck:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(L("블리자드 목록에도 등록"), 1, 1, 1); GameTooltip:AddLine(L("올리기를 누르면 블리자드 파티 만들기 창을 던전 · 설명을 채워서 열어요. 게임 규칙상 [등록]은 거기서 한 번 눌러 주세요."), 0.8, 0.75, 0.73, true); GameTooltip:Show() end)
    ck:SetScript("OnLeave", function() GameTooltip:Hide() end)
    M.ck = ck
    local go = CreateFrame("Button", nil, po); go:SetHeight(38); go:SetPoint("BOTTOMLEFT", 14, 12); go:SetPoint("BOTTOMRIGHT", -14, 12)
    go.edge = Rect(go, 6, C.acc, 1, "ARTWORK", 0)
    go.fill = RR2(go, 5, C.bg, "ARTWORK", 1, 1)
    go.t = Font(go, 13, C.acc); go.t:SetPoint("CENTER")
    go:SetScript("OnClick", function() R.Post() end)
    go:SetScript("OnEnter", function(self) self.over = true; PaintRight() end)
    go:SetScript("OnLeave", function(self) self.over = false; PaintRight() end)
    M.go = go
    M.mode = "post"
    R.Refill()
    -- 다시 올리기 남은 시간 · 1초마다
    local acc = 0
    M:SetScript("OnUpdate", function(_, el) acc = acc + el; if acc > 1 then acc = 0; if M.mode == "post" then PaintRight() end end end)
end

-- 말풍선 (상대 = 왼쪽 동그라미 + 회색 · 나 = 오른쪽 분홍 · 채널 글 = 주황 줄)
local function Bubble(i)
    local b = M.bubs[i]
    if b then return b end
    b = CreateFrame("Frame", nil, M.msgs)
    b.bg = Rect(b, 10, { 1, 1, 1 }, 1)
    b.stripe = b:CreateTexture(nil, "ARTWORK"); b.stripe:SetTexture(ns.WHITE); b.stripe:SetWidth(3); b.stripe:SetPoint("TOPLEFT", 0, -4); b.stripe:SetPoint("BOTTOMLEFT", 0, 4); b.stripe:SetVertexColor(1, 0.6, 0.35, 1)
    b.t = Font(b, 12); b.t:SetPoint("TOPLEFT", 10, -8); b.t:SetJustifyH("LEFT"); b.t:SetWordWrap(true)
    b.av = M.msgs:CreateTexture(nil, "ARTWORK"); b.av:SetTexture(MEDIA .. "circle"); b.av:SetSize(24, 24)
    b.ini = Font(M.msgs, 10.5, C.ink)
    b.time = Font(M.msgs, 10, C.tx3)
    b.lab = Font(M.msgs, 10.5, C.tx3)
    M.bubs[i] = b
    return b
end
local function HideBubble(b) b:Hide(); b.av:Hide(); b.ini:Hide(); b.time:Hide(); b.lab:Hide() end
-- 대화 상대의 르엘 메신저 기록 · 안 읽은 말 수
function R.Cv(who)
    local p = PostOf(who)
    if not (ns.MsgrKeyOf and ns.MsgrDB) then
        -- 르엘 메신저가 없을 때 (르엘 던전 단독판): 여기서 따로 적어 둔 귓속말
        local w = Short(p and p.full or who)
        return w and R.wlog[w] or nil
    end
    local key = ns.MsgrKeyOf(p and p.full or who)
    return key and ns.MsgrDB().convs[key] or nil
end
-- 르엘 메신저가 없을 때 쓰는 귓속말 기록 (이번 접속 동안 · 사람마다 최근 40줄)
R.wlog = {}
function R.WLog(name, me, text, cls)
    if ns.MsgrKeyOf and ns.MsgrDB then return end
    if type(name) ~= "string" or Secret(name) or type(text) ~= "string" or Secret(text) then return end
    local w = Short(name)
    if not w then return end
    local cv = R.wlog[w]
    if not cv then cv = { lines = {} }; R.wlog[w] = cv end
    if cls then cv.cls = cls end
    cv.lines[#cv.lines + 1] = { me = me, x = text, t = time() }
    while #cv.lines > 40 do table.remove(cv.lines, 1) end
    cv.t = time()
end
function R.Conv(who)
    local cv = R.Cv(who)
    return cv and cv.lines or {}
end
-- 대화 상대 직업: 글 → 귓속말 GUID → 메신저 대화에 남은 직업 순서로
local wcls = {}
function R.Cls(who)
    if not who then return nil end
    local p = PostOf(who)
    if p and p.class then return p.class end
    if wcls[who] then return wcls[who] end
    local cv = R.Cv(who)
    return cv and cv.cls or nil
end
R.wcls = wcls
R.t0 = time()   -- 접속하기 전의 옛 기록은 안 읽은 말로 세지 않아요
function R.Unread(who)
    local lines = R.Conv(who)
    local from = M and M.seen[who] or R.t0
    local n = 0
    for i = #lines, 1, -1 do
        local ln = lines[i]
        if ln.me or (ln.t or 0) <= from then break end   -- 내가 답했으면 그 앞은 읽은 것
        if not ln.sys then n = n + 1 end
    end
    return n
end
function R.Seen(who)
    local lines = R.Conv(who)
    local ln = lines[#lines]
    M.seen[who] = math.max(M.seen[who] or R.t0, ln and ln.t or 0)
end
function R.Initial(w) return (tostring(w):match("^[%z\1-\127\194-\244][\128-\191]*") or "?") end
-- 왼쪽 기둥 동그라미
function R.Av(i)
    local a = M.avs[i]
    if a then return a end
    a = CreateFrame("Button", nil, M.rail); a:SetSize(40, 40)
    a.ring = a:CreateTexture(nil, "ARTWORK", nil, 1); a.ring:SetTexture(MEDIA .. "circle"); a.ring:SetSize(40, 40); a.ring:SetPoint("CENTER"); a.ring:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 1)
    a.gap = a:CreateTexture(nil, "ARTWORK", nil, 2); a.gap:SetTexture(MEDIA .. "circle"); a.gap:SetSize(36, 36); a.gap:SetPoint("CENTER"); a.gap:SetVertexColor(C.bg[1], C.bg[2], C.bg[3], 1)
    a.c = a:CreateTexture(nil, "ARTWORK", nil, 3); a.c:SetTexture(MEDIA .. "circle"); a.c:SetSize(32, 32); a.c:SetPoint("CENTER")
    a.ini = Font(a, 12.5, C.ink); a.ini:SetPoint("CENTER", 0, 0)
    a.b = CreateFrame("Frame", nil, a); a.b:SetSize(18, 15); a.b:SetPoint("TOPRIGHT", 3, 2); a.b:SetFrameLevel(a:GetFrameLevel() + 3)
    a.b.bg = Rect(a.b, 7, C.acc, 1); a.b.t = Font(a.b, 9.5, C.ink); a.b.t:SetPoint("CENTER")
    -- 마우스를 올리면 왼쪽 위 작은 ✕ = 대화 닫기 (그 사람이 또 귓속말하면 다시 생겨요)
    a.x = CreateFrame("Button", nil, a); a.x:SetSize(16, 16); a.x:SetPoint("TOPLEFT", -3, 3); a.x:SetFrameLevel(a:GetFrameLevel() + 4)
    a.x.bg = Rect(a.x, 8, { 0.165, 0.13, 0.14 }, 1); a.x.ring = Rect(a.x, 8, C.bg, 1, "BACKGROUND", -1)
    a.x.ic = a.x:CreateTexture(nil, "OVERLAY"); a.x.ic:SetTexture("Interface\\Buttons\\UI-StopButton"); a.x.ic:SetSize(10, 10); a.x.ic:SetPoint("CENTER")
    a.x.ic:SetDesaturated(true); a.x.ic:SetVertexColor(C.tx[1], C.tx[2], C.tx[3], 1)
    a.x:Hide()
    local function showX(on) if on then a.x:Show() elseif not (a:IsMouseOver() or a.x:IsMouseOver()) then a.x:Hide() end end
    a.x:SetScript("OnClick", function()
        local w = a.who
        if not w then return end
        for k = #chatTabs, 1, -1 do if chatTabs[k] == w then table.remove(chatTabs, k) end end
        if chatWith == w then chatWith = nil end
        a.x:Hide(); GameTooltip:Hide()
        PaintRight()
    end)
    a.x:SetScript("OnEnter", function(self)
        self.bg:SetColor(C.acc, 1); self.ic:SetVertexColor(C.ink[1], C.ink[2], C.ink[3], 1)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(L("대화 닫기"), 1, 1, 1)
        GameTooltip:AddLine(L("목록에서만 빼요 · 또 귓속말이 오면 다시 생겨요"), 0.8, 0.75, 0.73, true); GameTooltip:Show()
    end)
    a.x:SetScript("OnLeave", function(self)
        self.bg:SetColor({ 0.165, 0.13, 0.14 }, 1); self.ic:SetVertexColor(C.tx[1], C.tx[2], C.tx[3], 1)
        GameTooltip:Hide(); showX(false)
    end)
    a:SetScript("OnEnter", function(self) showX(true); if self.who then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(self.who, 1, 1, 1); GameTooltip:Show() end end)
    a:SetScript("OnLeave", function() GameTooltip:Hide(); C_Timer.After(0.05, function() showX(false) end) end)
    M.avs[i] = a
    return a
end

-- 르엘 던전 창: 대화 목록 먼저 (한 줄 = 한 사람 · 마지막 말 · 시간 · 안 읽은 수) → 누르면 그 대화
function R.Row(i)
    local b = M.lrows[i]
    if b then return b end
    b = CreateFrame("Button", nil, M.lst); b:SetHeight(52)
    b:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 58); b:SetPoint("TOPRIGHT", -8, -8 - (i - 1) * 58)
    b.edge = Rect(b, 7, C.acc, 0.3, "BACKGROUND", -1)
    b.bg = Smooth(ns.RoundRect(b, 7, C.raise, "BACKGROUND", 0, 1)); b.bg:SetColor(C.raise, 1)
    b.c = b:CreateTexture(nil, "ARTWORK"); b.c:SetTexture(MEDIA .. "circle"); b.c:SetSize(30, 30); b.c:SetPoint("LEFT", 10, 0)
    b.ini = Font(b, 12.5, C.ink); b.ini:SetPoint("CENTER", b.c, "CENTER", 0, 0)
    b.tm = Font(b, 10, C.tx3); b.tm:SetPoint("TOPRIGHT", -10, -9); b.tm:SetJustifyH("RIGHT")
    b.nm = Font(b, 12.5, C.tx); b.nm:SetPoint("TOPLEFT", 50, -8); b.nm:SetPoint("RIGHT", b, "RIGHT", -50, 0); b.nm:SetJustifyH("LEFT"); b.nm:SetWordWrap(false)
    b.tx = Font(b, 11, C.tx3); b.tx:SetPoint("BOTTOMLEFT", 50, 9); b.tx:SetPoint("RIGHT", b, "RIGHT", -34, 0); b.tx:SetJustifyH("LEFT"); b.tx:SetWordWrap(false)
    b.b = CreateFrame("Frame", nil, b); b.b:SetSize(18, 15); b.b:SetPoint("BOTTOMRIGHT", -9, 8)
    b.b.bg = Rect(b.b, 7, { 0.88, 0.22, 0.29 }, 1); b.b.t = Font(b.b, 9.5, { 1, 1, 1 }); b.b.t:SetPoint("CENTER")
    -- 마우스를 올리면 시간 자리에 × = 목록에서 빼기 (또 귓속말이 오면 다시 생겨요)
    b.x = TextBtn(b, "×", 14, C.tx3); b.x:SetPoint("TOPRIGHT", -5, -3); b.x:Hide()
    b.x:SetScript("OnClick", function()
        for k = #chatTabs, 1, -1 do if chatTabs[k] == b.who then table.remove(chatTabs, k) end end
        if chatWith == b.who then chatWith = nil end
        GameTooltip:Hide(); PaintRight()
    end)
    local function Over(on)
        on = on or b:IsMouseOver()
        b.x:SetShown(on and true or false); b.tm:SetShown(not on)
        b.edge:SetColor(C.acc, on and 1 or (b.un and 0.6 or 0.25))
    end
    b.Over = Over
    b:SetScript("OnEnter", function() Over(true) end)
    b:SetScript("OnLeave", function() Over(false) end)
    b.x:HookScript("OnEnter", function(self)
        Over(true)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(L("대화 닫기"), 1, 1, 1)
        GameTooltip:AddLine(L("목록에서만 빼요 · 또 귓속말이 오면 다시 생겨요"), 0.8, 0.75, 0.73, true); GameTooltip:Show()
    end)
    b.x:HookScript("OnLeave", function() GameTooltip:Hide(); Over(false) end)
    b:SetScript("OnClick", function() chatWith = b.who; R.list = false; PaintRight() end)
    M.lrows[i] = b
    return b
end
function R.PaintList()
    for _, b in ipairs(M.lrows) do b:Hide() end
    local n = 0
    for i, w in ipairs(chatTabs) do
        if i > 8 then break end
        n = i
        local b = R.Row(i)
        b.who = w
        local cr, cg, cb = ClassRGB(R.Cls(w))
        b.c:SetVertexColor(cr, cg, cb, 1); b.ini:SetText(R.Initial(w))
        b.nm:SetText(w); b.nm:SetTextColor(cr, cg, cb)
        local lines, last = R.Conv(w), nil
        for k = #lines, 1, -1 do
            local ln = lines[k]
            if not ln.sys and type(ln.x) == "string" and not Secret(ln.x) then last = ln break end
        end
        local un = R.Unread(w)
        b.un = un > 0
        if last then
            b.tx:SetText((last.me and (L("나") .. ": ") or "") .. Clean(last.x)); b.tm:SetText(last.t and date("%H:%M", last.t) or "")
        else
            local p = PostOf(w)
            b.tx:SetText(p and R.ShortD(p.key) or L("귓속말")); b.tm:SetText("")
        end
        local tc = un > 0 and C.tx or C.tx3
        b.tx:SetTextColor(tc[1], tc[2], tc[3])
        b.b:SetShown(un > 0); b.b.t:SetText(un > 99 and "99" or un)
        b.Over(false)
        b:Show()
    end
    M.lst.hint:ClearAllPoints(); M.lst.hint:SetPoint("TOP", 0, -8 - n * 58 - 10)
end
-- 이미 우리 파티 · 공격대에 있는 사람인지
function R.InGroup(w)
    if not w or not (IsInGroup and IsInGroup()) then return false end
    local raid = IsInRaid and IsInRaid()
    for i = 1, (GetNumGroupMembers and GetNumGroupMembers()) or 0 do
        local n = UnitName((raid and "raid" or "party") .. i)
        if n and not Secret(n) and Short(n) == Short(w) then return true end
    end
    return false
end
function R.InvShow()
    local on = chatWith and CanInvite() and not R.InGroup(chatWith) and true or false
    M.bk.inv:SetShown(on)
    M.bk.nm:SetPoint("RIGHT", on and -76 or -14, 0)
end
function R.ListInit()
    M.lrows = {}
    M.lst = CreateFrame("Frame", nil, M.chat); M.lst:SetAllPoints(); M.lst:Hide()
    M.lst.hint = Font(M.lst, 10.5, C.tx3); M.lst.hint:SetText(L("누르면 대화가 열려요"))
    -- 대화 안: 위 띠에 [< 목록] · 상대 이름 · 다른 사람의 안 읽은 수
    local bk = CreateFrame("Frame", nil, M.chat); bk:SetPoint("TOPLEFT"); bk:SetPoint("TOPRIGHT"); bk:SetHeight(42); bk:Hide()
    M.bk = bk
    bk.b = TextBtn(bk, "< " .. L("목록"), 11.5, C.acc); bk.b:SetPoint("LEFT", 10, 0)
    bk.b:SetScript("OnClick", function() R.list = true; PaintRight() end)
    bk.n = CreateFrame("Frame", nil, bk); bk.n:SetSize(18, 15); bk.n:SetPoint("LEFT", bk.b, "RIGHT", 1, 0)
    bk.n.bg = Rect(bk.n, 7, { 0.88, 0.22, 0.29 }, 1); bk.n.t = Font(bk.n, 9.5, { 1, 1, 1 }); bk.n.t:SetPoint("CENTER")
    bk.nm = Font(bk, 12.5, C.tx); bk.nm:SetPoint("LEFT", bk.b, "RIGHT", 28, 0); bk.nm:SetPoint("RIGHT", -14, 0); bk.nm:SetJustifyH("LEFT"); bk.nm:SetWordWrap(false)
    -- 이름 오른쪽 [초대] (혼자이거나 파티장 · 부공대장일 때만 · 이미 우리 파티면 숨겨요)
    if ns.DUI and ns.DUI.Btn then bk.inv = ns.DUI.Btn(bk, L("초대"), true, 58) else bk.inv = OBtn(bk, 24); bk.inv:Label(L("초대")) end
    bk.inv:SetPoint("RIGHT", -10, 0)
    bk.inv:SetScript("OnClick", function()
        local p, cv = PostOf(chatWith), R.Cv(chatWith)
        Invite(p and p.full or cv and cv.name or chatWith)
    end)
    bk:RegisterEvent("GROUP_ROSTER_UPDATE"); bk:RegisterEvent("PARTY_LEADER_CHANGED")
    bk:SetScript("OnEvent", function() if M.hosted and bk:IsVisible() then R.InvShow() end end)
    M:HookScript("OnShow", function() if M.hosted then PaintRight() end end)   -- 창을 다시 열 때 그사이 온 말까지
end

function PaintChat()
    if not M then return end
    local has = #chatTabs > 0
    if M.hosted then
        if has and not chatWith then R.list = true end
        local list = has and R.list or false
        M.lst:SetShown(list); M.bk:SetShown(has and not list); M.hl:SetShown(has and not list)
        if list then
            M.rail:Hide(); M.head:Hide(); M.main:Hide(); M.empty:Hide()
            R.PaintList()
            return
        end
        if has then
            local un = 0
            for _, w in ipairs(chatTabs) do if w ~= chatWith then un = un + R.Unread(w) end end
            M.bk.n:SetShown(un > 0); M.bk.n.t:SetText(un > 99 and "99" or un)
            M.bk.nm:SetText(chatWith); M.bk.nm:SetTextColor(ClassRGB(R.Cls(chatWith)))
            R.InvShow()
        end
    end
    if has and not chatWith then chatWith = chatTabs[1] end
    M.rail:SetShown(has and not M.hosted); M.main:SetShown(has); M.head:SetShown(has and not M.hosted); M.empty:SetShown(not has)
    if not has then return end
    local p = PostOf(chatWith)
    if M:IsVisible() then R.Seen(chatWith) end   -- 창이 닫혀 있으면 읽은 걸로 치지 않아요
    -- 기둥
    for _, a in ipairs(M.avs) do a:Hide() end
    for i, w in ipairs(chatTabs) do
        if i > 8 then break end
        local a = R.Av(i)
        a.who = w
        local cr, cg, cb = ClassRGB(R.Cls(w))
        a.c:SetVertexColor(cr, cg, cb, 1)
        a.ini:SetText(R.Initial(w))
        local on = w == chatWith
        a.ring:SetShown(on); a.gap:SetShown(on)
        a.c:SetAlpha(on and 1 or 0.55); a.ini:SetAlpha(on and 1 or 0.7)
        local un = on and 0 or R.Unread(w)
        a.b:SetShown(un > 0); a.b.t:SetText(un)
        a:ClearAllPoints(); a:SetPoint("TOP", M.rail, "TOP", 0, -10 - (i - 1) * 46)
        a:SetScript("OnClick", function() chatWith = w; PaintRight() end)
        a:Show()
    end
    -- 머리
    local r, g, bb = ClassRGB(R.Cls(chatWith))
    M.who:SetText(chatWith); M.who:SetTextColor(r, g, bb)
    M.who:SetWidth(math.min(M.who:GetStringWidth() or 80, 110))
    M.sub:SetText(p and R.ShortD(p.key) or L("귓속말"))
    M.sub:SetWidth(math.max(30, CW - 30 - M.who:GetWidth() - 7 - M.inv:GetWidth() - 10))
    -- W2 카드: 무엇에 귓말 중인지
    local cd = M.card
    local showCard = p and p.key and true or false
    if showCard then
        local e = p.e
        if not e and p.blz == nil then for _, x in ipairs(blz) do if x.who == p.who and not x.solo then e = x break end end end
        local a = time() - (p.t or time())
        cd.src:SetText(((p.blz or (e and not posts[p.who])) and L("블리자드") or L("채널")) .. " · " .. Ago(a))
        cd.nm:SetText(p.who or "?"); cd.nm:SetTextColor(ClassRGB(p.class))
        cd.nm:SetWidth(math.min(cd.nm:GetStringWidth() or 80, 120))
        local nn = e and tonumber(e.n)
        cd.dn:SetText(R.ShortD(p.key) .. (nn and ("  " .. L("파티") .. " " .. (nn > 5 and (L("%d명")):format(nn) or (nn .. "/5"))) or ""))
        for _, d in ipairs(cd.dots) do d:Hide() end
        if e and nn and nn <= 5 then
            local dx = (cd.nm:GetWidth() or 60) + 14 + (cd.dn:GetStringWidth() or 60) + 8
            for k = 1, 5 do
                local d = cd.dots[k]
                d:ClearAllPoints(); d:SetPoint("TOPLEFT", cd, "TOPLEFT", dx + (k - 1) * 11, -25)
                local c = e.members and e.members[k]
                if c then local cr, cg, cb = ClassRGB(c ~= "?" and c or nil); d:SetVertexColor(cr, cg, cb, 1) else d:SetVertexColor(0.25, 0.21, 0.2, 1) end
                d:Show()
            end
        end
        local txt = Clean(p.text or "")
        cd.tx:SetText(txt ~= "" and txt or L("(메모 없음)"))
        local th = math.min(cd.tx:GetStringHeight() or 14, 30)
        cd:SetHeight(40 + th + 32)
        -- 이미 귓속말 중이라 [신청]은 빼요 · 오른쪽 [초대]는 내가 혼자이거나 파티장일 때만
        cd.ap:Hide()
        cd.go:ClearAllPoints(); cd.go:SetPoint("BOTTOMLEFT", 6, 5)
        cd.inv:SetShown(CanInvite() and true or false)
        cd.go:SetScript("OnClick", function()
            sel = p.key
            if ns.DungeonSelect then ns.DungeonSelect(p.key) end
            if Refresh and F and F:IsShown() then Refresh() end
        end)
        cd:Show()
        M.msgs:ClearAllPoints(); M.msgs:SetPoint("TOPLEFT", 10, -(cd:GetHeight() + 14)); M.msgs:SetPoint("BOTTOMRIGHT", -10, 88)
    else
        cd:Hide()
        M.msgs:ClearAllPoints(); M.msgs:SetPoint("TOPLEFT", 10, -8); M.msgs:SetPoint("BOTTOMRIGHT", -10, 88)
    end
    -- 빠른 답장 칩
    local qs = {}
    local role = MyRole()
    if p and p.need[role] then qs[#qs + 1] = (L("%s 자리 있나요?")):format(L(ROLE_NAME[role])) end
    qs[#qs + 1] = L("지금 갈게요!")
    local cls = select(1, UnitClass("player"))
    qs[#qs + 1] = (L("%d %s %s예요")):format(UnitLevel("player") or 60, cls or "", L(role == "T" and "탱커" or role == "H" and "힐러" or "딜러"))
    local x = 10
    local maxX = CW - (M.hosted and 0 or 52) - 10
    for i, b in ipairs(M.quick) do
        local text = qs[i]
        b:Hide()
        if text then
            b.t:SetText(text)
            local w = math.floor((b.t:GetStringWidth() or 60) + 22)
            if x + w <= maxX then
                b:SetWidth(w); b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", M.main, "BOTTOMLEFT", x, 54)
                b:SetScript("OnClick", function() local n = p and p.full or chatWith; if n then Whisper(text, n) end end)
                b:Show()
                x = x + w + 5
            end
        end
    end
    -- 말풍선: 채널 글(맨 처음) + 귓속말 기록 · 최신이 아래
    for _, b in ipairs(M.bubs) do HideBubble(b) end
    local items = {}
    if p and not showCard and Clean(p.text or "") ~= "" then items[#items + 1] = { post = true, x = Clean(p.text), t = p.t } end
    local lines = R.Conv(chatWith)
    for i = math.max(1, #lines - 14), #lines do
        local ln = lines[i]
        if ln and not ln.sys and type(ln.x) == "string" and not Secret(ln.x) then items[#items + 1] = { me = ln.me, x = ln.x, t = ln.t } end
    end
    local W2 = (CW - (M.hosted and 0 or 52)) - 20
    local maxH = M.msgs:GetHeight() or 300
    local y, n = 0, 0
    for k = #items, 1, -1 do
        local it = items[k]
        n = n + 1
        local b = Bubble(n)
        local tw = it.me and (W2 - 62) or (W2 - 92)   -- 옆에 시간(약 32) 자리
        b.t:SetWidth(tw); b.t:SetText(it.x)
        local uw = tw
        if b.t.GetUnboundedStringWidth then local ok, w = pcall(b.t.GetUnboundedStringWidth, b.t); if ok and w then uw = math.min(tw, w + 2) end end
        b.t:SetWidth(uw)
        local th = b.t:GetStringHeight() or 14
        b:SetSize(uw + 20, th + 16)
        -- 받은 말이 이어지는 묶음의 맨 위 말풍선에 이름 (누구 말인지 바로 보이게)
        local prev = items[k - 1]
        local nameTop = (not it.me) and not it.post and (not prev or prev.me or prev.post)
        local h = b:GetHeight() + ((it.post or nameTop) and 15 or 0)
        if y + h > maxH and n > 1 then HideBubble(b) break end
        b:ClearAllPoints(); b.time:ClearAllPoints(); b.av:ClearAllPoints()
        b.time:SetText(it.t and date("%H:%M", it.t) or "")
        if it.me then
            b.bg:SetColor(C.acc, 1); b.t:SetTextColor(C.ink[1], C.ink[2], C.ink[3]); b.stripe:Hide()
            b:SetPoint("BOTTOMRIGHT", M.msgs, "BOTTOMRIGHT", 0, y)
            b.time:SetPoint("BOTTOMRIGHT", b, "BOTTOMLEFT", -5, 1)
        else
            b.bg:SetColor(it.post and { 0.17, 0.13, 0.14 } or C.raise, 1); b.t:SetTextColor(C.tx[1], C.tx[2], C.tx[3]); b.stripe:SetShown(it.post and true or false)
            b:SetPoint("BOTTOMLEFT", M.msgs, "BOTTOMLEFT", 30, y)
            b.time:SetPoint("BOTTOMLEFT", b, "BOTTOMRIGHT", 5, 1)
            b.av:SetPoint("TOPLEFT", b, "TOPLEFT", -30, 0); b.av:SetVertexColor(r, g, bb, 1); b.av:Show()
            b.ini:ClearAllPoints(); b.ini:SetPoint("CENTER", b.av, "CENTER", 0, 0); b.ini:SetText(R.Initial(chatWith)); b.ini:Show()
            if it.post then
                b.lab:ClearAllPoints(); b.lab:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 2, 3)
                b.lab:SetText("|cff" .. string.format("%02x%02x%02x", r * 255, g * 255, bb * 255) .. chatWith .. "|r  " .. L("채널 글")); b.lab:Show()
            elseif nameTop then
                b.lab:ClearAllPoints(); b.lab:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 2, 3)
                b.lab:SetText("|cff" .. string.format("%02x%02x%02x", r * 255, g * 255, bb * 255) .. chatWith .. "|r"); b.lab:Show()
            end
        end
        b:Show(); b.time:Show()
        y = y + h + 8
    end
end

-- 내 직업이 할 수 있는 역할 (게임이 못 하는 역할은 등록에서 받지 않아요 · 예: 흑마법사 = 딜러만)
function R.CanRoles()
    if UnitGetAvailableRoles then
        local ok, t, h, d = pcall(UnitGetAvailableRoles, "player")
        if ok and (t or h or d) then return { T = t and true or false, H = h and true or false, D = d and true or false } end
    end
    local _, cls = UnitClass("player")
    local by = { WARRIOR = "TD", PALADIN = "THD", DRUID = "THD", PRIEST = "HD", SHAMAN = "THD", MONK = "THD", DEATHKNIGHT = "TD", DEMONHUNTER = "TD" }
    local sv = by[cls or ""] or "D"
    return { T = sv:find("T") and true or false, H = sv:find("H") and true or false, D = true }
end
-- 혼자 등록 칸 그리기
function R.PaintSolo()
    local so = M.solo
    Dict()
    local can = R.CanRoles()
    M.soloRole = M.soloRole or MyRole()
    if not can[M.soloRole] then M.soloRole = can.D and "D" or can.H and "H" or "T" end
    if M.soloRoleSent ~= M.soloRole then M.soloRoleSent = M.soloRole; R.SetRoles(M.soloRole) end
    for _, b in ipairs(so.rb) do
        local on = b.r == M.soloRole
        local okR = can[b.r]
        b.edge:SetColor(on and C.acc or C.edge, on and 1 or (okR and 0.25 or 0.08)); b.fill:SetColor(on and C.raise or C.bg, 1)
        local c = on and C.acc or (okR and C.tx2 or C.tx3)
        b.t:SetTextColor(c[1], c[2], c[3]); b:SetAlpha(okR and 1 or 0.45)
        b.off = not okR
    end
    local lvl = UnitLevel("player") or 60
    so.lv:SetText((L("내 레벨 %d")):format(lvl))
    -- 목록: 지금 고른 던전 먼저 + 내 레벨에 맞는 던전 (낮은 순 · 7줄까지)
    local list, seen = {}, {}
    if sel and INFO[sel] then list[1] = sel; seen[sel] = true end
    local fit = {}
    for k, v in pairs(INFO) do if not seen[k] and v.lo <= lvl and lvl <= v.hi and v.hi > v.lo then fit[#fit + 1] = k end end
    table.sort(fit, function(a, b) if INFO[a].lo ~= INFO[b].lo then return INFO[a].lo < INFO[b].lo end return a < b end)
    for _, k in ipairs(fit) do if #list < 5 then list[#list + 1] = k end end
    M.soloPick = M.soloPick or {}
    if sel and M.soloSel ~= sel then M.soloSel = sel; M.soloPick[sel] = true end   -- 보고 있는 던전은 처음에 골라 둬요
    M.soloKeys = {}
    for i, b in ipairs(so.dl) do
        local k = list[i]
        b.key = k
        if k then
            local on = M.soloPick[k] and true or false
            if on then M.soloKeys[#M.soloKeys + 1] = k end
            b.bb:SetColor(on and C.acc or C.raise, 1); b.v:SetShown(on)
            b.t:SetText(R.ShortD(k)); b.s:SetText(INFO[k].lo .. "~" .. INFO[k].hi)
            b:Show()
        else b:Hide() end
    end
    local real = R.RealBox() and not IsInGroup()
    if real then pcall(R.RealBoxBorrow, so.rh) else R.RealBoxReturn() end
    real = R.rboxOn and true or false
    so.rh:SetShown(real); so.sl4:SetShown(not real); so.memo:SetShown(not real); so.sl3b:SetShown(not real)
    so.sl3:SetText(real and L("추가 설명 (직접 쓰면 블리자드 목록에 보여요)") or L("붙일 말"))
    local cx, cw = 14, CW - 28
    local rtxt = real and R.rbox and (R.rbox:GetText() or "") or ""
    for i, b in ipairs(so.chips) do
        local w = not real and R.SoloChips()[i] or nil   -- 진짜 칸에서는 칩을 못 써요: 애드온이 넣은 글은 게임이 받지 않아요
        b.word = w
        if w then
            b.t:SetText(w)
            local bw = (b.t:GetStringWidth() or 30) + 20
            if cx - 14 + bw > cw then b:Hide(); b.word = nil
            else
                local on = M.soloChip and M.soloChip[w]
                if real then on = rtxt:find(w, 1, true) and true or false end
                b:SetWidth(bw); b:ClearAllPoints(); b:SetPoint("TOPLEFT", so, "TOPLEFT", cx, -250)
                b.edge:SetColor(on and C.acc or C.edge, on and 1 or 0.25); b.fill:SetColor(on and C.raise or C.bg, 1)
                local c = on and C.acc or C.tx2
                b.t:SetTextColor(c[1], c[2], c[3])
                b:Show(); cx = cx + bw + 6
            end
        else b:Hide() end
    end
    local desc = R.SoloDesc()
    so.dv:SetText(desc ~= "" and not real and ("|cff9a8c74" .. L("채널 글에 붙는 말") .. "|r  " .. desc) or "")
    local d = DB()
    so.ck.bb:SetColor(d.soloChan and C.acc or C.raise, 1); so.ck.v:SetShown(d.soloChan and true or false)
    so.pv:SetText(d.soloChan and #M.soloKeys > 0 and ("「" .. R.SoloText() .. "」") or "")
    if d.solo and not R.Active() and time() - (d.solo.t or 0) > 5 then d.solo = nil end   -- 게임이 내렸으면 정리
    local live = d.solo and R.Active()
    local grp = IsInGroup()
    local hot = so.go.over and not grp
    so.go.edge:SetColor(grp and C.edge or C.acc, grp and 0.15 or 1); so.go.fill:SetColor(hot and C.acc or C.bg, 1)
    local fg = grp and C.tx3 or (hot and C.ink or C.acc)
    so.go.t:SetTextColor(fg[1], fg[2], fg[3])
    so.go.t:SetText(grp and L("파티 중에는 혼자 등록을 못 해요") or (live and d.solo.role ~= M.soloRole) and L("이 역할로 다시 등록") or live and L("혼자 등록 중 · 눌러서 내리기") or (#M.soloKeys > 1 and (L("블리자드 목록에 혼자 등록 · 던전 %d개")):format(#M.soloKeys) or L("블리자드 목록에 혼자 등록")))
end

local function PaintPost()
    M.key = sel
    M.dname:SetText(sel and R.ShortD(sel) or L("왼쪽에서 던전을 골라 주세요"))
    M.party:SetText((L("지금 파티 %d/5")):format(R.GroupN()))
    for r, row in pairs(M.rows) do
        local k = M.cnt[r] or 0
        row.num:SetText(k); local col = k > 0 and C.tx or C.tx3
        row.num:SetTextColor(col[1], col[2], col[3])
    end
    R.PaintChips()
    local d = DB()
    M.ck.b:SetShown(true)
    M.ck.bb:SetColor(d.blzToo and C.acc or C.raise, 1); M.ck.v:SetShown(d.blzToo and true or false)
    local my = d.my
    local wait = my and (120 - (time() - my.t)) or 0
    if wait > 0 then
        M.go.edge:SetColor(C.edge, 0.15); M.go.fill:SetColor(C.bg, 1); M.go.t:SetTextColor(C.tx3[1], C.tx3[2], C.tx3[3])
        M.go.t:SetText((L("다시 올리기 %d:%02d 뒤")):format(math.floor(wait / 60), wait % 60))
    else
        local hot = M.go.over
        M.go.edge:SetColor(C.acc, 1); M.go.fill:SetColor(hot and C.acc or C.bg, 1)
        local fg = hot and C.ink or C.acc
        M.go.t:SetTextColor(fg[1], fg[2], fg[3])
        M.go.t:SetText(my and L("고친 글 올리기") or L("채널에 올리기"))
    end
    if not M.edited and M.lastKey ~= sel then M.lastKey = sel; R.Refill() end
end

function PaintRight()
    if not M then return end
    if M.down then local my = DB().my; M.down:SetShown(my and (time() - my.t) < 1800 or false) end
    local mode = M.mode or "post"
    for _, b in ipairs(M.mt) do
        local on = b.mode == mode
        local col = on and C.tx or C.tx3
        b.t:SetTextColor(col[1], col[2], col[3]); b.u:SetShown(on)
        b:SetWidth(b.t:GetStringWidth() or 40)
    end
    local un = 0
    for _, w in ipairs(chatTabs) do un = un + R.Unread(w) end
    M.mt[1].t:SetText(L("대화") .. (un > 0 and (" |cfff0a6b8" .. un .. "|r") or (#chatTabs > 0 and (" " .. #chatTabs) or "")))
    local kind = M.postKind or "party"
    M.chat:SetShown(mode == "chat"); M.post:SetShown(mode == "post" and kind == "party")
    M.solo:SetShown(mode == "post" and kind == "solo"); M.seg:SetShown(mode == "post")
    for _, b in ipairs(M.seg.b) do
        local on = b.kind == kind
        b.edge:SetColor(on and C.acc or C.edge, on and 1 or 0.25); b.fill:SetColor(on and C.acc or C.bg, 1)
        local c = on and C.ink or C.tx2
        b.t:SetTextColor(c[1], c[2], c[3])
    end
    if M.ttl then
        M.ttl:SetShown(M.hosted and true or false)
        M.ttl:SetText(mode == "chat" and L("귓속말 대화") or L("올리기"))
    end
    if mode == "chat" then PaintChat() elseif kind == "solo" then R.PaintSolo() else PaintPost() end
end

function OpenChat(p)
    if not M then BuildChat() end
    chatWith = p.who
    for i = #chatTabs, 1, -1 do if chatTabs[i] == p.who then table.remove(chatTabs, i) end end
    table.insert(chatTabs, 1, p.who)
    while #chatTabs > 8 do table.remove(chatTabs) end
    M.mode = "chat"; R.list = false
    M:Show()
    PaintRight()
end

----------------------------------------------------------------------
-- 토끼 알림
----------------------------------------------------------------------
local toast
local said = {}
function ToastCheck(p)
    do return end   -- 토끼 알림은 뺐어요 (필요 없다고 하셔서 · 2026-12)
    local d = DB()
    if not d.toast then return end
    local _, gd = Goals()
    if not (gd[p.key] or d.watch[p.key]) then return end
    if (d.mute[p.key] or 0) > time() then return end
    if d.hide[p.key] then return end
    local role = MyRole()
    if not p.need[role] then return end
    local k = p.who .. p.key
    if said[k] and time() - said[k] < 120 then return end
    said[k] = time()
    if not toast then
        toast = CreateFrame("Frame", "LeelUI_LFGToast", UIParent)
        toast:SetSize(300, 116); toast:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -240, -200); toast:SetFrameStrata("DIALOG")
        ns.RoundPlate(toast, 14, { 0.1, 0.07, 0.06, 0.97 }, { 1, 0.81, 0.44, 0.7 })
        local ic = toast:CreateTexture(nil, "ARTWORK"); ic:SetTexture(MEDIA .. "bunny"); ic:SetSize(30, 30); ic:SetPoint("TOPLEFT", 12, -12)
        toast.h = Font(toast, 11.5, { 1, 0.85, 0.54 }); toast.h:SetPoint("TOPLEFT", 52, -12)
        toast.d = Font(toast, 14, { 1, 1, 1 }); toast.d:SetPoint("TOPLEFT", toast.h, "BOTTOMLEFT", 0, -3)
        toast.w = Font(toast, 11.5); toast.w:SetPoint("TOPLEFT", toast.d, "BOTTOMLEFT", 0, -3); toast.w:SetWidth(236); toast.w:SetJustifyH("LEFT"); toast.w:SetWordWrap(false)
        toast.open = Btn(toast, 180, 24, PINK, { 0.16, 0.08, 0.1 }, L("보드 열기"), nil); toast.open:SetPoint("BOTTOMLEFT", 12, 10)
        toast.mute = CreateFrame("Button", nil, toast); toast.mute:SetSize(80, 24); toast.mute:SetPoint("BOTTOMRIGHT", -10, 10)
        toast.mute.t = Font(toast.mute, 11.5, DIM); toast.mute.t:SetPoint("CENTER"); toast.mute.t:SetText(L("그만 알림"))
        toast:Hide()
    end
    toast.h:SetText("★ " .. L("내 BiS 자리") .. " · " .. L(ROLE_NAME[role]) .. " " .. L("구해요"))
    toast.d:SetText(DName(p.key))
    local item = p.items[1] and GetItemInfo(p.items[1])
    toast.w:SetText(p.who .. (item and (" · " .. L("남은 선입") .. " [" .. item .. "]") or ""))
    toast.open:SetScript("OnClick", function() toast:Hide(); sel = p.key; ns.LFGBoardOpen(); OpenChat(p) end)
    toast.mute:SetScript("OnClick", function() DB().mute[p.key] = time() + 3600; toast:Hide(); P((L("%s 알림을 1시간 껐어요")):format(DName(p.key))) end)
    toast:Show()
    if d.sound then pcall(PlaySoundFile, MEDIA .. "leel_at_pager.ogg", "Master") end
    C_Timer.After(14, function() if toast:IsShown() then toast:Hide() end end)
end

----------------------------------------------------------------------
-- 열기 · 이벤트
----------------------------------------------------------------------
function ns.LFGBoardOpen()
    if not F then Build() end
    if not M then BuildChat() end
    F:Show(); M:Show(); PaintRight()
end
function ns.LFGBoardToggle()
    if F and F:IsShown() then F:Hide() else ns.LFGBoardOpen() end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("CHAT_MSG_CHANNEL")
ev:RegisterEvent("CHAT_MSG_WHISPER")
ev:RegisterEvent("CHAT_MSG_WHISPER_INFORM")
for _, e in ipairs({ "LFG_LIST_SEARCH_RESULTS_RECEIVED", "LFG_LIST_SEARCH_RESULT_UPDATED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e, ...)
    if e == "CHAT_MSG_CHANNEL" then
        local text, author, _, chName, _, _, _, _, baseName, _, _, guid = ...
        local ok, err = pcall(OnChannel, text, author, chName, baseName, guid)
    elseif e == "CHAT_MSG_WHISPER" or e == "CHAT_MSG_WHISPER_INFORM" then
        local my = DB().my
        if e == "CHAT_MSG_WHISPER" and my and time() - my.t < 1800 then my.wh = (my.wh or 0) + 1; if F and F:IsShown() then Refresh() end end
        do   -- 귓속말 GUID로 직업 기억 (글 없이 귓속말만 온 사람도 직업 색으로)
            local _, from = ...
            local guid = select(12, ...)
            local w = (type(from) == "string" and not Secret(from)) and Short(from) or nil
            if w and type(guid) == "string" and not Secret(guid) and GetPlayerInfoByGUID then
                local ok, _, c = pcall(GetPlayerInfoByGUID, guid)
                if ok and type(c) == "string" and not Secret(c) and c ~= "" then R.wcls[w] = c end
            end
        end
        do   -- 르엘 메신저가 없으면 여기서 대화를 적어요 (받은 말 · 내가 보낸 말)
            local text, who = ...
            R.WLog(who, e == "CHAT_MSG_WHISPER_INFORM", text, nil)
        end
        if e == "CHAT_MSG_WHISPER" then
            local _, from = ...
            local w = (type(from) == "string" and not Secret(from)) and Short(from) or nil
            if w and ((my and time() - my.t < 1800) or posts[w]) then
                for k = #chatTabs, 1, -1 do if chatTabs[k] == w then table.remove(chatTabs, k) end end
                table.insert(chatTabs, 1, w)
                while #chatTabs > 8 do table.remove(chatTabs) end
            end
        end
        if M and M:IsShown() then C_Timer.After(0.1, PaintRight) end
    else
        if e == "LFG_LIST_SEARCH_RESULTS_RECEIVED" then ns.lfgStat = ns.lfgStat or {}; ns.lfgStat.t = time() end
        ReadBlz()
        if F and F:IsShown() then Refresh() end
    end
end)

----------------------------------------------------------------------
-- 내려놓기 알약 (A안): 보드를 닫아도 내 모집 글이 살아 있으면 화면 위 가운데에 작은 알약
--   토끼 · 모집 중 · 던전 n/5 · 파티 점 · 다시 올리기 시간 · 귓속말 수 · [펼치기]  · 끌어서 옮겨요
----------------------------------------------------------------------
local Pill
local function MyLive()
    local my = DB().my
    return my and (time() - my.t) < 1800 and my or nil
end
local function PillBuild()
    local p = CreateFrame("Button", "LeelUI_LFGPill", UIParent)
    p:SetHeight(30); p:SetFrameStrata("MEDIUM"); p:SetClampedToScreen(true)
    local pt = DB().pillPt
    if pt then p:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4]) else p:SetPoint("TOP", UIParent, "TOP", 0, -14) end
    p:SetMovable(true); p:RegisterForDrag("LeftButton"); p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    p:SetScript("OnDragStart", p.StartMoving)
    p:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local a, _, b, x, y = self:GetPoint(1)
        DB().pillPt = { a, b, math.floor(x + 0.5), math.floor(y + 0.5) }
    end)
    p.edge = Rect(p, 15, C.acc, 0.55, "BACKGROUND", 1)
    p.fill = RR2(p, 14, { C.bg[1], C.bg[2], C.bg[3] }, "BACKGROUND", 2, 1)
    p.fill:SetColor({ C.bg[1], C.bg[2], C.bg[3] }, 0.92)
    p.ic = p:CreateTexture(nil, "ARTWORK"); p.ic:SetTexture(MEDIA .. "roll_sub_lfg"); p.ic:SetSize(18, 18); p.ic:SetPoint("LEFT", 10, 0)
    p.t = Font(p, 12); p.t:SetPoint("LEFT", p.ic, "RIGHT", 6, 0)
    p.dots = {}
    for k = 1, 5 do
        local d = p:CreateTexture(nil, "ARTWORK"); d:SetTexture(MEDIA .. "circle"); d:SetSize(8, 8)
        p.dots[k] = d
    end
    p.tm = Font(p, 11.5, C.tx3)
    p.wb = CreateFrame("Frame", nil, p); p.wb:SetHeight(20)
    p.wb.bg = Rect(p.wb, 10, { 0.23, 0.13, 0.16 }, 1, "ARTWORK", 0)
    p.wb.t = Font(p.wb, 11, C.acc); p.wb.t:SetPoint("CENTER")
    p.open = Font(p, 11.5, C.acc); p.open:SetText(L("펼치기"))
    p:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" then
            -- 오른쪽 클릭: 다시 올리기 (기다릴 시간이 끝났을 때만)
            local my = MyLive(); if my and time() - my.t >= 120 and ns.LFGRight then ns.LFGRight.Repost(); self:Paint() end
            return
        end
        if ns.LFGBoardOpen then ns.LFGBoardOpen() end
    end)
    p:SetScript("OnEnter", function(self)
        self.edge:SetColor(C.acc, 0.95)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        local my = MyLive()
        GameTooltip:SetText(L("르엘 파티 찾기"), 1, 0.56, 0.64)
        if my then GameTooltip:AddLine(my.text, 0.9, 0.85, 0.83, true) end
        GameTooltip:AddLine(L("클릭: 보드 펼치기 · 오른쪽 클릭: 다시 올리기 · 끌어서 옮기기"), 0.7, 0.64, 0.62, true)
        GameTooltip:Show()
    end)
    p:SetScript("OnLeave", function(self) self.edge:SetColor(C.acc, 0.55); GameTooltip:Hide() end)
    -- 귓속말이 새로 오면 테두리 반짝
    p.ag = p:CreateAnimationGroup(); p.ag:SetLooping("BOUNCE")
    local a = p.ag:CreateAnimation("Alpha"); a:SetFromAlpha(1); a:SetToAlpha(0.55); a:SetDuration(0.45)
    p.seenWh = 0
    function p:Paint()
        local my = MyLive()
        if not my then self:Hide(); return end
        local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
        if n < 1 then n = 1 end
        self.t:SetText("|cffff8fa3" .. L("모집 중") .. "|r  " .. tostring(DName(my.key)) .. "  |cffffffff" .. math.min(n, 5) .. "/5|r")
        local x = 10 + 18 + 6 + math.ceil(self.t:GetStringWidth() or 100) + 8
        local units = { "player", "party1", "party2", "party3", "party4" }
        for k = 1, 5 do
            local d = self.dots[k]
            d:ClearAllPoints(); d:SetPoint("LEFT", self, "LEFT", x + (k - 1) * 11, 0)
            local u = units[k]
            if UnitExists(u) then
                local _, c = UnitClass(u)
                local cr, cg, cb = ClassRGB(c)
                d:SetVertexColor(cr, cg, cb, 1)
            else d:SetVertexColor(0.3, 0.25, 0.26, 1) end
        end
        x = x + 5 * 11 + 6
        local wait = 120 - (time() - my.t)
        self.tm:ClearAllPoints(); self.tm:SetPoint("LEFT", self, "LEFT", x, 0)
        if wait > 0 then self.tm:SetText((L("%d:%02d 뒤")):format(math.floor(wait / 60), wait % 60)); self.tm:SetTextColor(C.tx3[1], C.tx3[2], C.tx3[3])
        else self.tm:SetText(L("다시 올리기")); self.tm:SetTextColor(1, 0.82, 0.4) end
        x = x + math.ceil(self.tm:GetStringWidth() or 30) + 10
        local wh = my.wh or 0
        if wh > 0 then
            self.wb.t:SetText((L("귓속말 %d")):format(wh))
            self.wb:SetWidth(math.ceil(self.wb.t:GetStringWidth() or 40) + 16)
            self.wb:ClearAllPoints(); self.wb:SetPoint("LEFT", self, "LEFT", x, 0); self.wb:Show()
            x = x + self.wb:GetWidth() + 8
            if wh > self.seenWh and not self.ag:IsPlaying() then self.ag:Play() end
        else self.wb:Hide() end
        self.open:ClearAllPoints(); self.open:SetPoint("LEFT", self, "LEFT", x, 0)
        x = x + math.ceil(self.open:GetStringWidth() or 30) + 12
        self:SetWidth(x)
        self:Show()
    end
    p.acc = 0
    p:SetScript("OnUpdate", function(self, el)
        self.acc = self.acc + el
        if self.acc < 0.5 then return end
        self.acc = 0
        if F and F:IsShown() then self:Hide() return end
        self:Paint()
    end)
    Pill = p
end
function ns.LFGPillUpdate()
    if (F and F:IsShown()) or (ns.DungeonShown and ns.DungeonShown()) then if Pill then Pill.ag:Stop(); Pill.seenWh = (MyLive() or {}).wh or 0; Pill:Hide() end return end
    if not MyLive() then if Pill then Pill:Hide() end return end
    if not Pill then PillBuild() end
    Pill:Paint()
end
do
    local pe = CreateFrame("Frame")
    pe:RegisterEvent("PLAYER_ENTERING_WORLD"); pe:RegisterEvent("GROUP_ROSTER_UPDATE"); pe:RegisterEvent("CHAT_MSG_WHISPER")
    pe:SetScript("OnEvent", function(_, e)
        -- 5인 파티가 다 차면 모집을 알아서 마쳐요 (알약 · 다시 올리기 · 블리자드 목록 내리기)
        if e == "GROUP_ROSTER_UPDATE" and DB().solo and IsInGroup() and R and R.SoloDrop then
            R.SoloDrop(true)
            P(L("파티에 들어가서 혼자 등록을 내렸어요"))
        end
        if e == "GROUP_ROSTER_UPDATE" and MyLive() and not (IsInRaid and IsInRaid()) then
            local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
            if n >= 5 and R and R.Drop then
                R.Drop(true)
                P(L("파티가 다 모여서 모집을 마쳤어요"))
            end
        end
        -- 모집 중에 남의 파티에 들어갔으면 (내가 파티장이 아니면) 내 모집은 내려요 · 잠깐 뒤에 확인 (파티장 정보가 늦게 와요)
        if e == "GROUP_ROSTER_UPDATE" and MyLive() then
            C_Timer.After(1.5, function()
                if MyLive() and IsInGroup() and UnitIsGroupLeader and not UnitIsGroupLeader("player") and R and R.Drop then
                    R.Drop(true)
                    P(L("다른 파티에 들어가서 내 모집을 내렸어요"))
                    ns.LFGPillUpdate()
                end
            end)
        end
        C_Timer.After(0.2, ns.LFGPillUpdate)
    end)
end

SLASH_LEELLFGB1 = "/파찾"
SLASH_LEELLFGB2 = "/lfgb"
SlashCmdList.LEELLFGB = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "시험" or msg == "test" then
        -- 가짜 글 몇 개 (내 창에만)
        local fake = {
            { "|cffc79c6e탱커형|r", "검바위 상층 선입 힐1 딜1 망토 남음", "WARRIOR" },
            { "힐러님", "검상 딜2 차비", "PRIEST" },
            { "곰돌이", "스칼 탱구 선입 단검 반지", "DRUID" },
            { "얼음토끼", "혈투 북 공물 힐구함 주사위", "MAGE" },
        }
        for _, f in ipairs(fake) do
            local who = f[1]:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            local n = Norm(f[2])
            local key = DungeonOf(n)
            if key then posts[who] = { who = who, full = who, key = key, text = f[2], need = Roles(n), method = Method(n), items = {}, t = time(), class = f[3] } end
        end
        P(L("시험 글 4개를 넣었어요 (진짜 채널 글이 아니에요 · 귓속말은 가짜 이름에게 가요)"))
        ns.LFGBoardOpen()
        return
    end
    ns.LFGBoardToggle()
end

----------------------------------------------------------------------
-- 르엘 던전 창이 불러요: 던전 하나의 파티 글 · 고르기 · 신청 · 귓속말
----------------------------------------------------------------------
function ns.LFGPostsFor(key)
    local out = {}
    if not key then return out end
    local now = time()
    for _, p in pairs(posts) do
        if p.key == key and now - (p.t or 0) <= EXPIRE then
            out[#out + 1] = { kind = "c", who = p.who, text = p.text, class = p.class, t = p.t, post = p, need = p.need, method = p.method and METHOD_NAME[p.method] }
        end
    end
    for _, e in ipairs(blz) do
        if e.key == key and e.who then
            local note = e.title and e.note and (e.title .. "  ·  " .. e.note) or e.note or e.title
            local cls = e.members and e.members[1] ~= "?" and e.members[1] or nil
            if e.solo then
                local offer = e.offerSet or (e.offer and { [e.offer] = 1 }) or {}
                -- 내 혼자 등록: 목록은 [새로 찾기] 전까지 예전 역할을 보여 줘서, 방금 등록한 역할로 그려요
                local sm = DB().solo
                local me = UnitName("player") or ""
                if sm and sm.role and type(e.who) == "string" and (e.who == me or e.who:sub(1, #me + 1) == me .. " ") then offer = { [sm.role] = 1 } end
                out[#out + 1] = { kind = "s", who = e.who, text = note or "", class = cls, t = now - (tonumber(e.age) or 0), lv = e.lv, offer = offer, e = e }
            else
                out[#out + 1] = { kind = "b", who = e.who, text = note or "", class = cls, t = now - (tonumber(e.age) or 0), n = e.n, max = e.max, need = e.need, roles = e.roles, e = e }
            end
        end
    end
    table.sort(out, function(a, b) return (a.t or 0) > (b.t or 0) end)
    return out
end
function ns.LFGSelect(key)
    sel = key; scroll = 0
    if F and F:IsShown() and Refresh then Refresh() end
    if M and M:IsShown() and M.mode == "post" then PaintRight() end
end
function ns.LFGApply(item) if item and item.e then ApplyBlz(item.e) end end
function ns.LFGWhisper(item)
    if not item then return end
    local p = item.post or (item.e and BlzPost(item.e))
    if not p then return end
    ns.LFGBoardOpen()
    OpenChat(p)
    -- 미리 선입 (P1): 빈 입력칸에 「60레벨 조드 입니다. 선입 ○○ 파티 가능한가요?」 · 고쳐서 Enter
    --   르엘이 채운 말을 손대지 않았으면 그 글의 던전 · 지금 선입으로 새로 채워요 (직접 쓴 말은 그대로)
    if M and M.eb and ns.DungeonPreMsg then
        local cur = M.eb:GetText()
        if cur == "" or cur == M.eb.pre then
            local msg = ns.DungeonPreMsg(p.key or (item.e and item.e.key))
            if msg then M.eb:SetText(msg); M.eb.pre = msg; M.eb:SetFocus(); M.eb:SetCursorPosition(#msg) end
        end
    end
end
-- 다른 던전을 고르면 르엘이 채워 둔 말(손대지 않은 것)은 지워요
function ns.LFGPreClear()
    if M and M.eb and M.eb.pre and M.eb:GetText() == M.eb.pre then M.eb:SetText(""); M.eb.pre = nil; M.eb:ClearFocus() end
end
function ns.LFGSearchNow() pcall(ReadBlz) end

-- 르엘 던전 창 안에 대화 · 모집 글 칸을 붙여요 (오른쪽 칸)
function ns.LFGHostChat(parent)
    local fresh = not F
    if not F then Build() end
    if not M then BuildChat() end
    -- 예전 파티 찾기 판은 만들기만 하고 숨겨요 (르엘 던전 창이 대신 보여 줘요)
    if fresh or (ns.DungeonHubOn and ns.DungeonHubOn()) then F:Hide() end
    if M.hosted == parent then return M end
    M.hosted = parent
    M:SetParent(parent)
    M:ClearAllPoints()
    M:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0); M:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    M:SetWidth(CW)
    M:SetFrameLevel(parent:GetFrameLevel() + 20)
    -- 대화 · 모집 글을 따로: 위 탭 대신 제목 한 줄 · 대화는 목록에서 골라요 (동그라미 기둥 없이)
    for _, b in ipairs(M.mt) do b:Hide() end
    if not M.ttl then
        M.ttl = Font(M, 13.5, C.acc); M.ttl:SetPoint("TOPLEFT", 14, -14)
        local ul = M:CreateTexture(nil, "ARTWORK"); ul:SetTexture(ns.WHITE); ul:SetHeight(1)
        ul:SetPoint("TOPLEFT", 8, -36); ul:SetPoint("TOPRIGHT", -8, -36); ul:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.35)
    end
    M.rail:Hide()
    M.main:ClearAllPoints(); M.main:SetPoint("TOPLEFT", M.chat, "TOPLEFT", 0, -43); M.main:SetPoint("BOTTOMRIGHT", M.chat, "BOTTOMRIGHT", 0, 0)
    if not M.lst then R.ListInit() end
    if not M.hbg then
        M.hbg = M:CreateTexture(nil, "BACKGROUND", nil, -7); M.hbg:SetTexture(ns.WHITE); M.hbg:SetAllPoints()
        M.hbg:SetVertexColor(C.bg[1], C.bg[2], C.bg[3], 1)
    end
    M:Hide()
    return M
end
-- 모집 글 쓰기 칸 열기 (그 던전으로)
function ns.LFGPost(key)
    if not M then return end
    if key then sel = key end
    M.mode = "post"; M:Show(); PaintRight()
end
function ns.LFGInvite(item)
    if not item then return end
    Invite((item.e and item.e.full) or item.who)
end
function ns.LFGSearchClick() if F then Search() end end
function ns.LFGRoleText(need)
    if type(need) ~= "table" then return "" end
    local o = {}
    for _, k in ipairs({ "T", "H", "D" }) do
        local v = need[k]
        if v and v ~= 0 then o[#o + 1] = L(ROLE_NAME[k] or k) .. ((type(v) == "number" and v > 1) and v or "") end
    end
    return table.concat(o, " ")
end
function ns.LFGCurrentSel() return sel end
function ns.LFGChatOpen()
    if not M then return end
    -- 여러 명이면 목록부터 · 한 명뿐이면 바로 그 대화
    R.list = #chatTabs ~= 1
    if #chatTabs == 1 then chatWith = chatTabs[1] end
    M.mode = "chat"; M:Show(); PaintRight()
end
function ns.LFGUnread()
    local un = 0
    for _, w in ipairs(chatTabs) do un = un + R.Unread(w) end
    return un
end
-- 르엘 던전 창 검색: 이름 · 영어 이름 · 줄임말 · 초성
function ns.LFGDungeonMatch(key, q)
    if not q or q == "" then return true end
    return DungeonMatch(key, Norm(q))
end
function ns.LFGChannelId() return R.Channel() end

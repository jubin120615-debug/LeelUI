-- Leel Frame / Core.lua
-- 진단 (그래픽 카드 · 해상도 · 30초 측정) · 등급 · 추천값 · 맞추기 · 되돌리기

local ADDON, ns = ...
local Get, GetNum, Set = ns.Get, ns.GetNum, ns.Set

----------------------------------------------------------------------
-- 항목 도우미
----------------------------------------------------------------------
function ns.Steps(o)
    if type(o.steps) == "function" then return o.steps() end
    return o.steps
end

function ns.CVar(o, raid)
    if raid then
        if not o.raid then return nil end
        return "raidG" .. o.cvar:sub(2)          -- graphicsShadowQuality → raidGraphicsShadowQuality
    end
    return o.cvar
end

function ns.Avail(o, raid)
    local cv = ns.CVar(o, raid)
    if not cv or Get(cv) == nil then return false end
    if o.need and not o.need() then return false end
    return true
end

-- 단계 이름 → 값
function ns.ValueOf(o, name)
    if o.slider then return math.max(0, math.min(9, (tonumber(name) or 1) - 1)) end
    for i, s in ipairs(ns.Steps(o)) do if s == name then return i - 1 end end
end

-- 값 → 화면 글자
function ns.Word(o, v)
    v = tonumber(v)
    if v == nil then return "-" end
    if o.slider then return tostring(v + 1) end
    local s = ns.Steps(o)[v + 1]
    local f = s and ns.WORD[s]
    return f and f() or tostring(v)
end

-- 이 컴퓨터에서 고를 수 있는 값인지 (게임 설정 창이 회색으로 막는 값은 피해요)
function ns.Supported(cvar, v, raid)
    local ok, err
    if cvar:find("raphics") and IsGraphicsSettingValueSupported then
        ok, err = pcall(IsGraphicsSettingValueSupported, cvar, v, raid and true or false)
    elseif IsGraphicsCVarValueSupported then
        ok, err = pcall(IsGraphicsCVarValueSupported, cvar, v)
    else
        return true
    end
    if not ok then return true end
    return err == nil or err == 0 or err == false
end

----------------------------------------------------------------------
-- 추천값
----------------------------------------------------------------------
-- tier: low · mid · good · high / raid: 공격대 · 전장 탭 값
function ns.Recommend(tier, raid)
    local t = ns.TIERS[tier] or ns.TIERS.mid
    local out = {}
    for _, o in ipairs(ns.OPTS) do
        if ns.Avail(o, raid) then
            local name = t[o.key]
            if o.key == "texture" and ns.db and ns.db.diag.lowVram then name = "FAIR" end
            if raid and ns.RAID_FIX[o.key] then name = ns.RAID_FIX[o.key] end
            local v = ns.ValueOf(o, name)
            if v and raid and ns.RAID_DOWN[o.key] then v = math.max(0, v - ns.RAID_DOWN[o.key]) end
            if v then
                -- 이 컴퓨터가 못 고르는 값이면 한 단계씩 내려요
                local cv = ns.CVar(o, raid)
                local tries = 0
                while v > 0 and not ns.Supported(cv, v, raid) and tries < 6 do v = v - 1; tries = tries + 1 end
                out[o.key] = v
            end
        end
    end
    return out
end

----------------------------------------------------------------------
-- 덤 항목: 계단 현상 · 저지연 · 리샘플링 (값을 바꿀 수 있는 것)
----------------------------------------------------------------------
local AA_WORD = { [0] = "없음", "FXAA 낮음", "FXAA 높음", "CMAA", "CMAA2" }
local LL_WORD = { [0] = "자동 감지", "사용 안 함", "기본 제공", "리플렉스", "리플렉스+부스트", "XeLL" }
local RS_WORD = { [0] = "포인트", "바이리니어", "바이큐빅", "FSR 1.0" }

local function CMAA2OK()
    if not AntiAliasingSupported then return nil end
    local ok, _, _, c2 = pcall(AntiAliasingSupported)
    if not ok then return nil end
    return c2 and true or false
end

ns.EXTRA = {
    { key = "aa", label = "계단 현상 방지", hint = "이미지 기반 · CMAA2",
      cur = function()
          local msaa = tonumber((Get("MSAAQuality") or "0"):match("^(%d+)")) or 0
          if msaa > 0 then return "msaa", "멀티샘플링" end
          local f = GetNum("ffxAntiAliasingMode") or 0
          return f, AA_WORD[f] or tostring(f)
      end,
      rec = function() if CMAA2OK() == false then return nil, "직접" end; return 4, "CMAA2" end,
      set = function() Set("MSAAQuality", "0"); Set("ffxAntiAliasingMode", 4) end,
      manual = "그래픽 맨 아래 「선택적 GPU 기능」을 켜고 게임을 다시 켜면 CMAA2가 생겨요" },
    { key = "lowlat", label = "저지연 모드",
      cur = function() local v = GetNum("LowLatencyMode"); return v, v and LL_WORD[v] or "-" end,
      rec = function()
          local n = (ns.GPU() or ""):lower()
          if n:find("nvidia") or n:find("geforce") or n:find("rtx") or n:find("gtx") then
              if ns.Supported("LowLatencyMode", 3) then return 3, LL_WORD[3] end
          elseif n:find("radeon") or n:find("amd") then
              return 1, LL_WORD[1]
          end
      end,
      set = function(v) Set("LowLatencyMode", v) end },
    { key = "resample", label = "리샘플링 품질", hint = "렌더링 스케일을 낮출 때 덜 뭉개져요",
      cur = function() local v = GetNum("ResampleQuality"); return v, v and RS_WORD[v] or "-" end,
      rec = function() return 3, RS_WORD[3] end,
      set = function(v) Set("ResampleQuality", v) end },
}

-- 애드온이 못 바꾸고 알려만 주는 것 (게임을 다시 켜야 하거나 창이 깜빡여서)
function ns.Manual()
    local out = {}
    local api = (Get("gxapi") or ""):lower()
    if api ~= "" and not api:find("12") then out[#out + 1] = { "그래픽 API", Get("gxapi"), "DirectX 12", "튕기면 그때만 11로" } end
    if GetNum("vsync") == 1 then out[#out + 1] = { "수직 동기화", "켬", "사용 안 함", "화면이 가로로 찢어지면 켜 두세요" } end
    if GetNum("gxMaxFrameLatency") == 3 and GetNum("vsync") ~= 1 then out[#out + 1] = { "삼중 버퍼링", "켬", "끔", "수직 동기화를 껐으면 같이 꺼요" } end
    local ad = ns.Adapters()
    if #ad > 1 and (Get("gxAdapter") or "") == "" then out[#out + 1] = { "그래픽 카드", "자동 감지", "직접 지정", "외장 카드를 못 잡을 때가 있어요" } end
    local ph = GetNum("physicsLevel")
    if ph and ph ~= 1 then out[#out + 1] = { "물리 상호 작용", ph == 0 and "없음" or "플레이어 · NPC", "플레이어만", "" } end
    return out
end

----------------------------------------------------------------------
-- 그래픽 카드 · 해상도
----------------------------------------------------------------------
function ns.Adapters()
    local f = C_VideoOptions and C_VideoOptions.GetGxAdapterInfo
    if not f then return {} end
    local ok, t = pcall(f)
    return (ok and type(t) == "table") and t or {}
end

function ns.GPU()
    local ad = ns.Adapters()
    if #ad == 0 then return nil end
    local want = Get("gxAdapter") or ""
    if want ~= "" then
        for _, a in ipairs(ad) do if a.name == want then return a.name, a.isLowPower end end
    end
    for _, a in ipairs(ad) do if not a.isLowPower then return a.name, a.isLowPower end end
    return ad[1].name, ad[1].isLowPower
end

-- 카드 이름 → 1 저사양 · 2 보통 · 3 여유 · 4 고사양 (모르면 nil)
function ns.GpuScore(name, lowPower)
    if not name then return nil end
    local n = name:lower()
    if n:find("rtx") then
        local d = tonumber(n:match("rtx%s*a?(%d%d%d%d)"))
        if d then
            local gen, cls = math.floor(d / 100), d % 100
            local s = (cls >= 80) and 4 or (cls >= 70) and 3 or 2
            if gen <= 20 then s = math.max(2, s - 1) end
            return s
        end
        return 3
    end
    if n:find("gtx") then
        local d = tonumber(n:match("gtx%s*(%d%d%d%d?)")) or 0
        if d >= 1070 then return 2 end
        return 1
    end
    if n:find("radeon") or n:find("amd") then
        local d = tonumber(n:match("rx%s*(%d%d%d%d)"))
        if d then
            local cls = d % 1000
            if d >= 9000 then return (cls >= 70) and 4 or 3 end
            if cls >= 800 then return 4 end
            if cls >= 700 then return 3 end
            if cls >= 600 or (d < 6000 and cls >= 500) then return 2 end
            return 1
        end
        if n:find("rx%s*%d%d%d") then return 1 end
        return 1                                     -- 내장 라데온
    end
    if n:find("arc") then return 2 end
    if n:find("intel") or n:find("uhd") or n:find("iris") then return 1 end
    if n:find("apple") then return 2 end
    if lowPower then return 1 end
    return nil
end

function ns.Resolution()
    local w, h = GetPhysicalScreenSize()
    return w or 0, h or 0
end

----------------------------------------------------------------------
-- 30초 측정: 0.5초마다 프레임 수를 세요
----------------------------------------------------------------------
local meas
function ns.Measure(sec, onTick, onDone)
    if meas then return end
    local f = CreateFrame("Frame")
    meas = { f = f, t = 0, bucket = 0, frames = 0, samples = {}, total = sec or 30 }
    f:SetScript("OnUpdate", function(_, el)
        local m = meas
        m.t = m.t + el; m.bucket = m.bucket + el; m.frames = m.frames + 1
        if m.bucket >= 0.5 then
            m.samples[#m.samples + 1] = m.frames / m.bucket
            m.bucket, m.frames = 0, 0
            if onTick then onTick(m.t / m.total, m.samples[#m.samples]) end
        end
        if m.t >= m.total then
            f:SetScript("OnUpdate", nil)
            local s = m.samples
            meas = nil
            table.sort(s)
            local sum = 0
            for _, v in ipairs(s) do sum = sum + v end
            local r = { avg = (#s > 0) and sum / #s or 0, min = s[1] or 0,
                p10 = s[math.max(1, math.floor(#s * 0.1))] or 0, p20 = s[math.max(1, math.floor(#s * 0.2))] or 0 }
            if onDone then onDone(r) end
        end
    end)
end
function ns.Measuring() return meas ~= nil end
function ns.StopMeasure() if meas then meas.f:SetScript("OnUpdate", nil); meas = nil end end

-- 프레임 고정 추천: 대부분(하위 20%) 나오는 값보다 조금 낮은 후보
--   60도 못 넘으면 nil (고정보다 등급을 낮추는 게 먼저)
function ns.CapFor(p20)
    local best
    for _, c in ipairs(ns.CAPS) do if p20 and c <= p20 * 0.95 then best = c end end
    return best
end

----------------------------------------------------------------------
-- 등급 정하기
-- answer: raid (레이드 · 전장에서만) · city (도시) · always (어디서나) · none (안 버벅여요)
----------------------------------------------------------------------
function ns.Classify()
    local d = ns.db.diag
    local why = {}
    local name, low = ns.GPU()
    local gs = ns.GpuScore(name, low)
    local s
    if gs then
        s = gs
        why[#why + 1] = (name or "") .. " → " .. ns.TIER_NAME[ns.TIER_ORDER[gs]]
    end
    local m = d.result
    if m then
        if not s then
            s = (m.avg < 45 and 1) or (m.avg < 80 and 2) or (m.avg < 130 and 3) or 4
            why[#why + 1] = ("측정 평균 %d"):format(m.avg)
        elseif m.p10 < 30 or m.avg < 45 then
            s = s - 1; why[#why + 1] = ("측정 최저 %d · 한 단계 낮춤"):format(m.p10)
        elseif m.avg >= 140 and m.p10 >= 90 then
            s = s + 1; why[#why + 1] = ("측정 평균 %d · 한 단계 올림"):format(m.avg)
        end
    end
    s = s or 2
    local w = ns.Resolution()
    if w >= 3200 and s < 4 then s = s - 1; why[#why + 1] = "4K 화면 · 한 단계 낮춤" end
    if d.answer == "always" or d.answer == "city" then
        s = s - 1; why[#why + 1] = (d.answer == "city" and "도시에서 버벅임" or "어디서나 버벅임") .. " · 한 단계 낮춤"
    elseif d.answer == "none" then
        s = s + 1; why[#why + 1] = "안 버벅임 · 한 단계 올림"
    end
    if gs then s = math.min(s, gs + 1) end
    s = math.max(1, math.min(4, s))
    return ns.TIER_ORDER[s], why
end

-- 한글 받침 따라 「로 / 으로」 (ㄹ 받침은 로)
function ns.Ro(word)
    local b1, b2, b3 = (word or ""):byte(-3, -1)
    if not b3 or b1 < 0xEA or b1 > 0xED then return "로" end
    local code = (b1 % 16) * 4096 + (b2 % 64) * 64 + (b3 % 64) - 0xAC00
    if code < 0 or code > 11171 then return "로" end
    local jong = code % 28
    return (jong == 0 or jong == 8) and "로" or "으로"
end

function ns.Tier()
    return (ns.db and ns.db.tier) or (ns.db and ns.db.diag.tier) or "mid"
end

----------------------------------------------------------------------
-- 맞추기 · 되돌리기
----------------------------------------------------------------------
local function AllCVars()
    local list = {}
    for _, o in ipairs(ns.OPTS) do
        list[#list + 1] = o.cvar
        local r = ns.CVar(o, true); if r then list[#list + 1] = r end
    end
    for _, c in ipairs({ "RAIDsettingsEnabled", "MSAAQuality", "ffxAntiAliasingMode", "LowLatencyMode", "ResampleQuality",
        "useMaxFPS", "maxFPS", "useMaxFPSBk", "maxFPSBk", "Contrast", "Brightness", "Gamma", "bloomUserMult", "RenderScale", "ResampleSharpness" }) do
        list[#list + 1] = c
    end
    return list
end

-- 처음 바꾸기 전에 한 번만 지금 값을 적어 둬요 (되돌리기용)
function ns.Backup()
    if ns.db.backup then return end
    local b = {}
    for _, c in ipairs(AllCVars()) do local v = Get(c); if v ~= nil then b[c] = v end end
    ns.db.backup = b
    ns.db.backupAt = date and date("%m월 %d일 %H:%M") or ""
end

function ns.Revert()
    local b = ns.db.backup
    if not b then return 0 end
    if InCombatLockdown() then ns.Print("전투가 끝나면 다시 눌러 주세요"); return 0 end
    local n = 0
    for c, v in pairs(b) do if Get(c) ~= v then Set(c, v); n = n + 1 end end
    ns.db.backup, ns.db.backupAt = nil, nil
    ns.Print(("원래 설정으로 되돌렸어요 (%d개)"):format(n))
    if ns.Refresh then ns.Refresh() end
    return n
end

-- 바뀔 항목 수 (점검표 · 진단 단추에 표시)
function ns.Diff(tier, raid)
    local rec = ns.Recommend(tier, raid)
    local n = 0
    for _, o in ipairs(ns.OPTS) do
        local v = rec[o.key]
        if v and GetNum(ns.CVar(o, raid)) ~= v then n = n + 1 end
    end
    if not raid then
        for _, e in ipairs(ns.EXTRA) do
            local rv = e.rec()
            local cv = e.cur()
            if rv and cv ~= rv then n = n + 1 end
        end
    end
    return n
end

local pending
function ns.Apply(tier, opts)
    opts = opts or {}
    if InCombatLockdown() then
        pending = { tier, opts }
        ns.Print("전투 중이라 끝나면 바로 맞출게요")
        return
    end
    ns.Backup()
    local n = 0
    for _, raid in ipairs({ false, true }) do
        if not raid or opts.raid ~= false then
            local rec = ns.Recommend(tier, raid)
            for _, o in ipairs(ns.OPTS) do
                local v, cv = rec[o.key], ns.CVar(o, raid)
                if v and cv and GetNum(cv) ~= v then Set(cv, v); n = n + 1 end
            end
        end
    end
    if opts.raid ~= false and GetNum("RAIDsettingsEnabled") ~= 1 then Set("RAIDsettingsEnabled", 1); n = n + 1 end
    for _, e in ipairs(ns.EXTRA) do
        local rv = e.rec()
        if rv and e.cur() ~= rv then e.set(rv); n = n + 1 end
    end
    if opts.cap then
        Set("useMaxFPS", 1); Set("maxFPS", opts.cap)
        Set("useMaxFPSBk", 1); Set("maxFPSBk", 30)
    end
    ns.db.tier = tier
    ns.Print(("%s 설정으로 맞췄어요 · %d개 바꿈"):format(ns.TIER_NAME[tier] or tier, n))
    if ns.Refresh then ns.Refresh() end
    return n
end

-- 점검표에서 한 줄만
function ns.ApplyOne(o, raid, v)
    if InCombatLockdown() then ns.Print("전투가 끝나면 다시 눌러 주세요"); return end
    ns.Backup()
    Set(ns.CVar(o, raid), v)
    if ns.Refresh then ns.Refresh() end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function()
    if pending then
        local p = pending; pending = nil
        ns.Apply(p[1], p[2])
    end
end)

-- Leel Frame / Data.lua
-- 그래픽 항목 · 등급별 추천값
--   값과 단계는 블리자드 포에버 설정 코드(Blizzard_SettingsDefinitions_Shared/Graphics.lua)와 같아요
--   추천값 기준: 넵민중 「[와우 포에버] 화질과 프레임 둘 다 잡는 법!」 영상

local ADDON, ns = ...

local function S(k, fb) local v = _G[k]; if type(v) == "string" and v ~= "" then return v end; return fb end
local function VO() return C_VideoOptions or {} end
local function Has(fn) local f = VO()[fn]; if not f then return true end; local ok, r = pcall(f); return ok and r and true or false end
ns.HasSecondary = function() return Has("IsSecondaryLightingSupported") end

-- 단계 이름 → 화면 글자 (게임 글자를 그대로 써요 · 한국어면 낮음 · 보통 · 좋음 · 높음 · 아주 높음)
ns.WORD = {
    DIS = function() return S("VIDEO_OPTIONS_DISABLED", "사용 안 함") end,
    EN = function() return S("VIDEO_OPTIONS_ENABLED", "사용함") end,
    LOW = function() return S("VIDEO_OPTIONS_LOW", "낮음") end,
    FAIR = function() return S("VIDEO_OPTIONS_FAIR", "보통") end,
    MED = function() return S("VIDEO_OPTIONS_MEDIUM", "좋음") end,
    HIGH = function() return S("VIDEO_OPTIONS_HIGH", "높음") end,
    ULTRA = function() return S("VIDEO_OPTIONS_ULTRA", "아주 높음") end,
    UH = function() return S("VIDEO_OPTIONS_ULTRA_HIGH", "최상") end,
    MIN = function() return S("VIDEO_OPTIONS_SFX_DENSITY_MIN", "필수") end,
    REDUCED = function() return S("VIDEO_OPTIONS_SFX_DENSITY_REDUCED", "감소") end,
    FULL = function() return S("VIDEO_OPTIONS_SFX_DENSITY_FULL", "모두") end,
    OFF = function() return "끔" end,
    ON = function() return "켬" end,
    STD = function() return S("VIDEO_OPTIONS_STANDARD", "보통") end,
    AGG = function() return S("VIDEO_OPTIONS_AGGRESSIVE", "공격적") end,
    BI = function() return "바이리니어" end, TRI = function() return "트라이리니어" end,
    X2 = function() return "2배" end, X4 = function() return "4배" end, X8 = function() return "8배" end, X16 = function() return "16배" end,
}

-- steps: 값 0부터 차례로 단계 이름 · slider: 값 0~9 (화면 숫자 = 값 + 1)
-- raid: 공격대 · 전장 탭에도 같은 항목이 있음 (raidGraphics...)
-- group 1 = 프레임이 크게 갈리는 것 · 2 = 낮춰도 이득 적음 · 3 = 꼭 지킬 것
ns.OPTS = {
    { key = "light", cvar = "graphicsLightMode", label = "보조 조명", hint = "가장 중요 · 한 단계에 수십 프레임", group = 1, raid = true,
      steps = { "FAIR", "MED", "HIGH", "ULTRA" }, need = ns.HasSecondary },
    { key = "compute", cvar = "graphicsComputeEffects", label = "계산 효과", hint = "아주 높음은 약 50프레임 손해", group = 1, raid = true,
      steps = { "LOW", "FAIR", "MED", "HIGH", "ULTRA" } },
    { key = "shadow", cvar = "graphicsShadowQuality", label = "그림자 품질", group = 1, raid = true,
      steps = { "LOW", "FAIR", "MED", "HIGH", "ULTRA", "UH" } },
    { key = "ssao", cvar = "graphicsSSAO", label = "SSAO", hint = "끄면 실내가 조금 밋밋해요", group = 1, raid = true,
      steps = { "DIS", "LOW", "MED", "HIGH", "ULTRA" } },
    { key = "pbr", cvar = "graphicsPBRLiquidDetail", label = "새 물 (물리 기반 액체)", hint = "낮춰도 프레임 이득이 거의 없어요", group = 2, raid = true,
      steps = { "LOW", "HIGH", "ULTRA" }, need = function() return Has("IsPBRWaterSupported") end },
    { key = "liquid", cvar = "graphicsLiquidDetail", label = "기존 물", group = 2, raid = true,
      steps = { "LOW", "FAIR", "MED", "HIGH" } },
    { key = "particle", cvar = "graphicsParticleDensity", label = "입자 밀도", group = 2, raid = true,
      steps = function() if ns.HasSecondary() then return { "LOW", "FAIR", "MED", "HIGH", "ULTRA" } end; return { "DIS", "LOW", "FAIR", "MED", "HIGH", "ULTRA" } end },
    { key = "depth", cvar = "graphicsDepthEffects", label = "깊이 기반 효과", group = 2, raid = true,
      steps = { "DIS", "LOW", "MED", "HIGH" } },
    { key = "texture", cvar = "graphicsTextureResolution", label = "텍스처 해상도", hint = "그래픽 메모리를 써요 · 4GB 이하만 낮춰요", group = 2, raid = true,
      steps = { "LOW", "FAIR", "HIGH" } },
    { key = "filter", cvar = "textureFilteringMode", label = "텍스처 필터링", group = 2,
      steps = { "BI", "TRI", "X2", "X4", "X8", "X16" } },
    { key = "view", cvar = "graphicsViewDistance", label = "가시 거리", group = 2, raid = true, slider = true },
    { key = "env", cvar = "graphicsEnvironmentDetail", label = "원거리 사물 표현", group = 2, raid = true, slider = true },
    { key = "clutter", cvar = "graphicsGroundClutter", label = "지면 사물", group = 2, raid = true, slider = true },
    { key = "spell", cvar = "graphicsSpellDensity", label = "주문 밀도", hint = "남의 주문 효과만 줄여요", group = 3, raid = true,
      steps = { "MIN", "REDUCED", "FULL" }, need = function() return Has("IsSpellVisualDensitySystemSupported") end },
    { key = "proj", cvar = "graphicsProjectedTextures", label = "텍스처 투영 효과", hint = "끄면 바닥 장판이 안 보여요", group = 3, raid = true,
      steps = { "DIS", "EN" } },
    { key = "target", cvar = "useTargetFPS", label = "목표 FPS", hint = "화질을 멋대로 뭉개요 · 끄기", group = 3,
      steps = { "OFF", "ON" } },
    { key = "vrs", cvar = "vrsValar", label = "VRS 모드", group = 3,
      steps = { "DIS", "STD", "AGG" } },
}

-- 등급별 추천 (slider 는 화면 숫자 · 단계는 이름)
--   mid = 영상 기본값 · good = 영상의 「여유가 있으면」 · low = 영상의 「저사양이면」 · high = 여유 + 조금 더
local BASE = { pbr = "HIGH", liquid = "MED", depth = "DIS", texture = "HIGH", filter = "X16",
    view = 7, env = 7, clutter = 5, spell = "MIN", proj = "EN", target = "OFF", vrs = "DIS" }
local function T(t) local o = {}; for k, v in pairs(BASE) do o[k] = v end; for k, v in pairs(t) do o[k] = v end; return o end
ns.TIERS = {
    low = T({ light = "FAIR", compute = "FAIR", shadow = "FAIR", ssao = "DIS", liquid = "FAIR", particle = "FAIR", filter = "X8", view = 5, env = 5, clutter = 4 }),
    mid = T({ light = "MED", compute = "MED", shadow = "MED", ssao = "DIS", particle = "MED" }),
    good = T({ light = "HIGH", compute = "HIGH", shadow = "MED", ssao = "MED", particle = "HIGH" }),
    high = T({ light = "HIGH", compute = "HIGH", shadow = "HIGH", ssao = "MED", particle = "HIGH", pbr = "ULTRA" }),
}
ns.TIER_ORDER = { "low", "mid", "good", "high" }
ns.TIER_NAME = { low = "저사양", mid = "보통", good = "여유", high = "고사양" }

-- 공격대 · 전장 탭: 영상 「그림자나 계산 효과 등을 한 단계 더 낮춰」 + 입자 한 단계 · SSAO 끔
ns.RAID_DOWN = { shadow = 1, compute = 1, particle = 1, light = 0 }
ns.RAID_FIX = { ssao = "DIS", spell = "MIN" }

-- 프레임 고정 후보 (영상: 80 · 100 · 120 중에서, 꾸준히 140 넘으면 140)
ns.CAPS = { 60, 80, 100, 120, 140 }

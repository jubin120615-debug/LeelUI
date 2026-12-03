-- LeelUI / Locale_en_gather.lua
-- 영어 번역: 채집 · 채광 (Gather.lua)

local _, ns = ...
local E, P, F = ns.EN, ns.EN_PAT, ns.EN_FRAG

E["르엘 채집"] = "Leel Gathering"
E["채집 · 채광 모드"] = "Gathering Mode"
E["채집 · 채광 모드 시작!"] = "Gathering mode on!"
E["채집 · 채광 모드를 껐어요."] = "Gathering mode off."
E["약초 채집"] = "Herbalism"; E["약초채집"] = "Herbalism"; E["약초 채집 "] = "Herbalism "
E["채광"] = "Mining"; E["채광 "] = "Mining "; E["약초 "] = "Herb "
E["약초"] = "Herb"; E["광석"] = "Ore"
E["번 돈"] = "Earned"; E["캠"] = "Gathered"; E["시간당"] = "Per hour"
E["길"] = "Route"; E["정류장"] = "Stop"; E["한 바퀴"] = "Loop"; E["분"] = " min"; E["분 전"] = " min ago"
E["가까운 곳부터"] = "Nearest first"; E["가까운 곳부터 "] = "Nearest first "
E["남은"] = "Left:"; E["곳"] = " spots"; E["1위 · "] = "#1 · "
E["숙련도"] = "Skill"; E["추천 지역"] = "Suggested zones"; E["오를 확률 높은 순"] = "Best for skill-ups"
E["캔 것"] = "Gathered"; E["기록 새로"] = "Reset log"; E["캐면 여기에 쌓여요"] = "Gathered items show up here"
E["다 캘 수 있어요"] = "You can gather everything here"
E["약초 채집을 안 배웠어요"] = "You don't know Herbalism"
E["채광을 안 배웠어요"] = "You don't know Mining"
E["필요 숙련도 "] = "Required skill "; E["캔 횟수 "] = "Times gathered "
E["방금 캠"] = "Just gathered"; E["곧 다시 날 듯"] = "Respawning soon"; E["있을 듯"] = "Likely there"; E["있음"] = "Yes"
E["Questie 자료 자리 · 아직 안 캠"] = "Questie spawn · not gathered yet"
E["귀한 거!"] = "Rare find!"
E["레이더"] = "Radar"
E["창 투명도"] = "Window opacity"
E["끌어서 바탕을 30 ~ 100% 로"] = "Drag to set background 30 ~ 100%"
E["끌어서 옮기기 · 오른쪽 클릭 = 숨기기 (길도 그만)"] = "Drag to move · right-click = hide (stops the route)"

-- 단추
E["건너뛰기"] = "Skip"; E["다시 짜기"] = "Re-plan"; E["그만"] = "Stop"; E["출발"] = "Start"
E["이 자리 넘기기"] = "Skip this spot"
E["캐기 어려운 곳이면 다음 정류장으로 바로 가요"] = "Hard to reach? Jump straight to the next stop"
E["단축키: 게임 설정 › 단축키 › 애드온 › 르엘 UI"] = "Keybind: Game Settings › Keybindings › AddOns › Leel UI"
E["지금 자리에서 다시 짜요 · 누를 때마다 앞쪽부터 ↔ 반대쪽부터"] = "Re-plans from where you stand · each click flips ahead ↔ behind"
E["채집 길을 멈춰요"] = "Stops the gathering route"
E["다시 짰어요 · 내 앞쪽부터 가요"] = "Re-planned · starting with spots ahead of you"
E["다시 짰어요 · 이번엔 내 뒤쪽 (반대쪽) 부터 가요"] = "Re-planned · starting with spots behind you this time"
E["넘겼어요:"] = "Skipped:"
E["전투 중"] = "In combat"

-- 알림
E["채집 길을 그만 따라가요."] = "Stopped following the gathering route."
E["지금 자리를 알 수 없어요."] = "Can't tell where you are right now."
E["이 지역 캔 자리를 지웠어요."] = "Cleared gathered spots for this zone."
E["이 지역엔 아직 캔 자리가 없어요. 돌아다니며 캐면 길이 생겨요."] = "No gathered spots in this zone yet. Gather as you explore and a route will form."
E["도착! 출발 → 도착 길을 다 돌았어요."] = "Arrived! You finished the route."
E["도착하면 그 지역 채집 길이 저절로 시작돼요."] = "The gathering route starts by itself when you arrive."
E["추천 지역 도착! 채집 길을 시작해요."] = "Arrived at the suggested zone! Starting the route."
E["추천 지역으로 길잡이를 꽂았어요:"] = "Waypoint set to the suggested zone:"
E["이 자리는 그때그때 이 중 하나가 나요 · 가까이 가면 Leel Spot 동전에 진짜 이름이 떠요"] = "One of these spawns here each time · get close and the Leel Spot coin shows which"
E["채집 레이더를 켰어요."] = "Gathering radar on."
E["채집 레이더를 껐어요. 다시 켜기 = /채집길 레이더"] = "Gathering radar off. Turn it back on with /채집길 레이더"

-- 단축키 목록
E["채집 길: 이 자리 건너뛰기"] = "Gathering route: skip this spot"
E["채집 레이더 켜기 / 끄기"] = "Toggle gathering radar"

-- 점검 (/채집길 점검)
E["채집 길 · 지도 %s · 내 자리 %s · 이 지역 캔 자리 %d · 전체 %d · 길 %s (%d)"] = "Route · map %s · position %s · gathered here %d · total %d · route %s (%d)"
E["Questie 자료 %s · 이 지역 자리 %d · 내 숙련도 약초 %s · 채광 %s"] = "Questie data %s · spots here %d · skill herb %s · mining %s"
E["지도 %s (%s) · 짝 지역 %s · 숙련도 맞는 자리 %d · 좌표 있는 자리 %d · 짝 표 %s"] = "Map %s (%s) · area IDs %s · spots for your skill %d · with coords %d · area table %s"
E["지도 그림: 층 %d (지도 판 %d) · 핀 %d · 1번 핀 %s · 보임 %s"] = "Map overlay: level %d (canvas %d) · pins %d · pin 1 %s · shown %s"
E["이 지도 Questie 자리: "] = "Questie spots on this map: "
E["종"] = " kinds"; E["그 밖의 캔 것"] = "More loot"
E["채집 자리 자료로 길 채우기"] = "Fill routes from gathering data"
E["포에버 채집 자리 2만 2천 곳 (GatherLite 자료) + Questie · 처음 가는 지역도 바로 길 · 내 숙련도로 캘 수 있는 것만"] = "22,000 Forever gathering spots (GatherLite data) + Questie · routes even in new zones · only what your skill can gather"

-- LeelUI / Locale_en_hub2.lua
-- 영어 번역: 허브 추가분 (채집 · 레이드 · 파티 · 메신저 · 새 소식 등)

local _, ns = ...
local E, P, F = ns.EN, ns.EN_PAT, ns.EN_FRAG

-- 채집 길
E["채집 길"] = "Gathering Route"
E["약초 채집 · 채광 가까운 곳부터"] = "Herbalism & Mining · nearest first"
E["약초 채집 · 채광 한 바퀴 길"] = "Herbalism & Mining loop route"
E["캔 자리와 Questie 자료로 내 자리에서 가까운 곳부터 길을 짜요 · 캐면 그 자리에서 다음 가까운 곳으로.\n토끼 버튼 Shift+클릭 = 채집 · 채광 모드 · 르엘 채집 창 · 가운데 레이더 · 지도 · 미니맵 정류장.\n/채집길 = 출발 / 그만 · /채집길 지우기 = 이 지역 캔 자리 지우기 · /채집길 숙련 = 숙련도 알림 미리 보기"] =
    "Plans a route from your gathered spots and Questie data, nearest first · after each gather it heads to the next closest.\nShift+click the bunny button = Gathering mode · Leel Gathering window · center radar · map · minimap stops.\n/채집길 = start / stop · /채집길 지우기 = clear this zone · /채집길 숙련 = preview the skill-up popup"
E["르엘 채집 창"] = "Leel Gathering window"
E["번 돈 · 캔 수 · 캘 것 · 건너뛰기 · 다시 짜기 · 숙련도 · 추천 지역 · 캔 것 (끌어서 옮기기 · – = 접기 · 오른쪽 클릭 = 숨기기)"] = "Earnings · gathers · targets · skip · re-plan · skill · suggested zones · loot (drag to move · – = collapse · right-click = hide)"
E["투명 레이더"] = "Transparent radar"
E["길을 따라갈 때 캐릭터 둘레에 크게 · 마우스 통과 · 위 = 보는 쪽 · 단축키 (게임 단축키 › 애드온 › 르엘 UI) · /채집길 레이더"] = "Large around your character while following a route · click-through · up = facing · keybind (Keybindings › AddOns › Leel UI) · /채집길 레이더"
E["레이더 크기"] = "Radar size"; E["레이더 거리 (m)"] = "Radar range (m)"
E["전투 중에도 레이더 진하게"] = "Keep radar bright in combat"
E["끄면 전투 중엔 레이더가 흐려져요"] = "When off, the radar dims in combat"
E["Questie 자료로 길 채우기"] = "Fill routes from Questie"
E["Questie가 깔려 있으면 처음 가는 지역도 바로 길 · 내 숙련도로 캘 수 있는 것만"] = "With Questie installed you get a route even in new zones · only what your skill can gather"
E["미니맵 정류장 점"] = "Minimap stop dots"
E["지금 갈 곳 = 숨쉬는 고리 · 다음 곳 = 잎 · 보석 · 방금 캔 곳 = 회색 점"] = "Current target = pulsing ring · next = leaf / gem · just gathered = grey dot"
E["길 정류장 번호 · 테두리 색 = 다시 났을까"] = "Route stop numbers · border color = respawned?"
E["다음 자리에 곡괭이 · 삽 표시"] = "Pickaxe / trowel over next spot"
E["다음 정류장 위에 도구질 표시가 떠요 · 게임 경유지 핀을 써서 지도에 노란 마름모가 같이 생겨요 (기본 끔)"] = "Shows a tool animation over the next stop · uses the game waypoint, so a yellow diamond also appears on the map (off by default)"
E["이 지역 길로 출발 / 그만"] = "Start / stop route in this zone"
E["이 지역 캔 자리 지우기"] = "Clear gathered spots in this zone"
E["번 골드 · 캔 수 · 당근 화살표 다음 정류장 · 캘 것 · 숙련도 · 캔 것 (끌어서 옮기기 · – = 접기 · 오른쪽 클릭 = 숨기기)"] = "Gold earned · gathers · next stop · targets · skill · loot (drag to move · – = collapse · right-click = hide)"
E["캔 자리를 기억해서 지역마다 한 바퀴 길을 짜요 (가까운 순서 + 꼬인 길 풀기).\n세계 지도 오른쪽 아래 판에서 캘 것 고르기 · 출발 · 화면 당근 화살표 · 미니맵 점.\n/채집길 = 출발 / 그만 · /채집길 지우기 = 이 지역 캔 자리 지우기"] = "Remembers where you gathered and plans a loop per zone.\n/채집길 = start / stop · /채집길 지우기 = clear this zone"

-- 레이드 프레임
E["르엘 레이드 프레임. 파티 칸과 같은 모양 · 그룹마다 한 줄 · 해제 키 · 클릭 주문 그대로.\n왼쪽 스위치는 다시 불러오기 후 적용 · 자리 옮기기는 이동 모드."] = "Leel raid frames. Same look as the party frames · one line per group · same dispel keys and click spells.\nThe left switch applies after /reload · move them in Move Mode."
E["파티 칸 모양 그대로 작게"] = "Smaller party-style frames"
E["방향"] = "Direction"
E["세로 = 그룹마다 세로 한 줄 (블리자드 기본과 같아요) · 가로 = 그룹마다 가로 한 줄"] = "Vertical = one column per group (like Blizzard's) · Horizontal = one row per group"
E["레이드 프레임 크기"] = "Raid frame size"; E["그룹 번호"] = "Group numbers"
E["기본 레이드 창 숨기기"] = "Hide default raid frames"
E["미리 보기 (가짜 20인 · 끌어서 옮기기)"] = "Preview (fake 20-man · drag to move)"
E["레이드 프레임 위치를 처음대로 돌렸어요."] = "Raid frames moved back to the default spot."
E["자리"] = "Position"

-- 파티 칸
E["늘 5인 (나 포함) · 탱커 → 딜 → 딜 → 딜 → 힐러 순서"] = "Always 5 (including you) · tank → dps → dps → dps → healer"
E["단축키 · 클릭 주문 설정"] = "Keybinds & click spells"
E["해제 = 칸에 마우스 올리고 키 · 힐 · 버프 등 주문을 클릭 / 키에 (전문화마다 따로)"] = "Dispel = hover a frame and press a key · put heals, buffs and more on clicks / keys (per spec)"
E["칸 위에선 단축바 도움 주문도 그 파티원에게"] = "Action-bar helpful spells go to the hovered member"
E["파티 칸에 마우스를 올리고 단축바 키 → 그 파티원에게 (힐 · 버프 같은 도움 주문만 · 공격 주문 · 매크로는 원래대로)"] = "Hover a party frame and press an action-bar key → cast on that member (helpful spells only · attacks and macros work as usual)"
E["내가 건 지속 치유 3칸 (왼쪽 아래) · 걸린 디버프 종류 색 칸 + 해제 칸 (오른쪽 위)"] = "Your 3 HoT slots (bottom left) · debuff type colors + dispel slot (top right)"
E["오른쪽 위 해제 칸에 풀릴 종류 색 · 못 푸는 건 자물쇠 + 누가 풀 수 있나 · 생존기 = 금빛 테"] = "Top-right dispel slot shows the dispellable type · locked if you can't, plus who can · defensives = gold border"
E["직업 아이콘 진하기"] = "Class icon strength"

-- 메신저
E["귓말 메신저"] = "Whisper Messenger"; E["카톡처럼 귓말 대화"] = "Chat-app style whispers"
E["귓말을 사람별 말풍선 대화로. 왼쪽 = 대화한 사람 (검색 · 친구/길드/배틀넷 · 고정 · 접속 점), 오른쪽 = 대화.\n채팅창 위 얼굴 줄: 귓말이 오면 얼굴이 두근두근 · 안 읽으면 분홍 고리 · 마우스 = 이름 · 레벨 · 직업 · 위치 · 클릭 = 메신저 · 오른쪽 클릭 = 줄에서 빼기. /귓말 = 열기"] =
    "Whispers as per-person bubble chats. Left = people (search · friends/guild/Battle.net · pin · online dot), right = the chat.\nFace row above chat: faces bounce on new whispers · pink ring = unread · hover = name, level, class, location · click = open · right-click = remove. /귓말 = open"
E["메신저 열기 (/귓말)"] = "Open messenger (/귓말)"; E["메신저 색"] = "Messenger color"
E["카톡 하늘"] = "Sky blue"; E["딸기우유"] = "Strawberry milk"; E["르엘 로즈"] = "Leel rose"; E["블랙 글래스"] = "Black glass"
E["귓말은 메신저에만"] = "Whispers only in messenger"; E["채팅창에는 귓말이 안 보이게"] = "Hide whispers from the chat window"
E["새 귓말 소리"] = "New whisper sound"; E["대화 기록 남기기"] = "Keep chat history"
E["사람마다 최근 50줄 · 끄면 접속을 끊을 때 지워요"] = "Last 50 lines per person · when off, cleared on logout"
E["바쁨 자동 답장"] = "Busy auto-reply"
E["\"지금 바빠요. 조금 뒤에 답할게요!\" · 사람마다 5분에 한 번"] = "\"I'm busy right now, I'll reply soon!\" · once per person every 5 min"
E["전투 중엔 조용히"] = "Quiet in combat"
E["귓말한 사람 얼굴을 채팅창 위에"] = "Faces of whisperers above chat"
E["채팅창 위 얼굴 줄"] = "Face row above chat"; E["얼굴 크기"] = "Face size"
E["채팅창 위"] = "Above chat"; E["채팅창 아래"] = "Below chat"
E["오래된 얼굴 정리"] = "Clean up old faces"
E["읽은 사람이 줄에서 빠지는 때 · 고정한 사람은 그대로"] = "When read faces leave the row · pinned ones stay"
E["안 함"] = "Never"; E["하루"] = "1 day"

-- 시전바 · 툴팁 · 기타
E["내 시전바 (블리자드)"] = "My cast bar (Blizzard)"; E["적 시전바 (블리자드)"] = "Enemy cast bar (Blizzard)"
E["게임 기본 시전바를 그대로 써요"] = "Uses the default game cast bar"
E["블리자드 기본 시전바를 쓰는 중 · 쉬어요"] = "Using Blizzard's cast bar · paused"
E["블리자드 기본 툴팁을 쓰는 중 · 쉬어요"] = "Using Blizzard's tooltip · paused"
E["얇은 바"] = "Thin bar"; E["소용돌이치는 무기"] = "Swirling weapon"; E["일월식"] = "Eclipse"; E["발자국"] = "Footprints"; E["크게"] = "Large"
E["모던 모드 대상의 대상 클릭"] = "Click target-of-target (Modern mode)"
E["모던 모드에서 대상의 대상 상자를 누르면 그 대상으로 바뀌어요 · 마우스를 올리면 툴팁"] = "In Modern mode, clicking the target-of-target box targets it · hover for a tooltip"
E["줄마다 1 · 2 · 3 …"] = "Number each row 1 · 2 · 3 …"
E["열기"] = "Open"
E["화면에 띄울 퀘스트 목록을 하나 골라요.\nLeel Quest는 받은 퀘 중 고른 것을 가까운 순서로 길 안내해요. /퀘판"] = "Pick which quest list to show on screen.\nLeel Quest guides your picked quests in nearest order. /퀘판"
E["애드온 오류가 나면 게임 기본 창 대신 토끼 알림이 떠요.\n'보기' → 카드를 캡처하거나 '코드 복사' → 채채TV 커뮤니티에 붙여넣으면 끝. (/르엘오류)"] = "When an addon error happens, a bunny alert shows instead of the default window.\n'View' → screenshot the card, or 'Copy code' → paste it in the ChaeChae TV community. (/르엘오류)"
E["최근 오류 보기 ("] = "View recent errors ("; E["개)"] = ")"; E["시세 비우기 ("] = "Clear price data ("
E["규칙 모두 지우기 (늘 보내기 "] = "Clear all rules (always send "
E[" · 남기기 "] = " · keep "; E[" · 안 보내기 "] = " · never send "; E[" · 게임 멈춤 "] = " · game paused "
E["지난 준비 시간 "] = "Last ready time "
E["사냥꾼 펫 초상화 테두리가 6조각 고리가 돼요.\n고리 색 = 만족도 (초록 행복 · 노랑 보통 · 빨강 불만) · 채운 조각 수 = 충성도 단계 (1~6).\n불만이면 빨간 빛이 숨쉬듯 · 마우스 올리면 피해 % · 충성도 · 오르는지 내려가는지."] =
    "Hunter pet portrait border becomes a 6-segment ring.\nRing color = happiness (green happy · yellow content · red unhappy) · filled segments = loyalty level (1~6).\nUnhappy pulses red · hover for damage %, loyalty and whether it's rising or falling."
E["사냥꾼이 아니어도 진짜 펫 창 자리에 \"시험 중\" 펫을 띄워요. 만족도 · 충성도 · 툴팁 · 배고파요 알림을 그대로 확인해요. /르엘펫시험 으로도 켜고 꺼요. /reload 하면 꺼져요."] =
    "Shows a \"test\" pet in the pet frame spot even if you're not a hunter. Check happiness, loyalty, tooltip and hungry alerts. Toggle with /르엘펫시험 too. Turns off on /reload."
E["시험 펫의 만족도를 고정해요. 자동이면 행복 → 보통 → 불만이 6초마다 돌아가요."] = "Locks the test pet's happiness. Auto cycles happy → content → unhappy every 6 seconds."
E["시험 펫의 충성도 단계를 고정해요 (1 반항 · 2 제멋대로 · 3 순종 · 4 믿음직 · 5 충실 · 6 단짝)."] = "Locks the test pet's loyalty level (1 rebellious · 2 unruly · 3 submissive · 4 dependable · 5 faithful · 6 best friend)."
E["여관 · 도시처럼 쉬는 곳에 있으면 초상화 오른쪽 위에 보라 Zz.\n마우스를 올리면 휴식 경험치(+32%)와 꽉 차기까지 남은 시간."] = "A purple Zz on your portrait while resting in an inn or city.\nHover for rested XP (+32%) and time until full."

-- 새 소식
E["르엘 BiS 창 · 찾기 · 내 세트"] = "Leel BiS window · search · my sets"
E["미니맵 LB 단추로 여는 BiS 창: WoWSims 세트 · 내 캐릭터에 입어 보기 · 던전별 좋은 드랍 · 찾기 탭 (얻는 곳 · 종류 · 세부 · 부위 · 능력치) · ★ 내 세트 여러 개 (1순위 · 대체) · 낀 템 초록 체크 · 던전 경로에 내 위치 · 장비 비교 말풍선 · 경매장 오류 고침"] =
    "BiS window from the minimap LB button: WoWSims sets · try them on your character · best drops per dungeon · search tab (source · type · subtype · slot · stats) · ★ multiple sets of your own (main · alternatives) · green check on equipped items · your position on the dungeon path · gear comparison bubble · auction house fix"
E["BiS 던전 큰 타일 · 경매장 장비 시세 · 지도 윗줄 정리"] = "BiS dungeon tiles · auction gear prices · map header cleanup"
E["BiS 던전: 보스 한 줄 + 드랍템 2칸 큰 타일 · 보스 얼굴 정리 (멈춤 · 고른 보스만 색) · 경매장 녹색 장비 시세를 블리자드 판매 칸에서 · 지도 좌표는 왼쪽 아래 · 찾기는 🔍 · 단추 모양 통일 · 던전 M = 경로 지도 · 전투 중 해제 디버프 · 귀속 확인 취소 고침 · 퀘 보상 툴팁"] =
    "BiS dungeons: one row per boss + two-column drop tiles · boss portraits tidied · auction prices for green gear from Blizzard's sell panel · map coordinates bottom left · 🔍 search · unified buttons · dungeon M = route map · dispellable debuffs in combat · bind-confirm cancel fix · quest reward tooltips"
E["가방 비우기 탭 · 경매장 목록 고침 · 지도 고른 퀘만 · 비행 띠 이어 보기"] = "Bag cleanup tab · auction list fix · map picked quests only · flight bar resume"
E["가방에 [비우기] 탭: 끝난 퀘스트 템을 모아 한 번에 버려요 · 경매장 올리기 목록이 위로 튀던 것 · 전문 기술 도구는 건너뛰기 · 지도에 고른 퀘 목표만 보는 알약 · 비행 중 /reload 해도 띠가 이어져요 · 곧 도착 글자 겹침 고침"] =
    "[Cleanup] tab in bags: gather finished quest items and delete them at once · auction posting list no longer jumps · profession tools skipped · map pill to show only picked quest objectives · flight bar survives /reload · fixed overlapping arrival text"
E["귓말 메신저 · 채팅창 위 얼굴 줄 · BiS 던전 정리"] = "Whisper messenger · face row above chat · BiS dungeon cleanup"
E["카톡 같은 귓말 메신저 (/귓말 · 색 4가지) · 귓말이 오면 채팅창 위 얼굴이 두근두근 · 안 읽으면 분홍 고리 · 클릭 = 대화 · 오른쪽 클릭 = 빼기 · 자동 역할을 특성 점수로 · BiS 던전 목록 게임과 똑같이 (스트라솔름 둘) · 우두머리 얼굴 카드 · 더 좋은 장비 팝업 없앰 · 시전 바 · 툴팁 블리자드 기본"] =
    "Chat-app style whisper messenger (/귓말 · 4 colors) · faces above chat bounce on new whispers · pink ring = unread · click = chat · right-click = remove · auto role from talent points · BiS dungeon list matches the game (two Stratholmes) · boss portrait cards · removed better-gear popup · Blizzard default cast bar & tooltip"
E["귓말 메신저 띄어쓰기 이름 고침"] = "Messenger fix for names with spaces"
E["이름에 띄어쓰기가 있는 캐릭터(\"창크 재력단\")에게 귓말이 안 가던 것 고침 · 상대가 접속해 있지 않으면 \"안 보내짐\" 표시"] = "Fixed whispers to characters with spaces in their names · shows \"not sent\" when they're offline"
E["비행 지도 도우미 · 직업 토끼 초상화"] = "Flight map helper · class bunny portraits"
E["비행 조련사 지도 옆 \"어디로 갈까요?\" · 반납할 곳 · 비행 지점 없는 곳도 가장 빠른 길(비행 + 배 + 달리기) · 미등록 비행 지점을 지도에 파란 ? · 포에버 배 노선 · 초상화 \"직업 토끼\""] =
    "\"Where to?\" next to the flight master map · quest turn-ins · fastest route even without a flight point (flight + boat + run) · undiscovered flight points as blue ? on the map · Forever boat routes · \"class bunny\" portraits"
E["파티 칸 새 모양 · 키 해제 · 클릭 주문 · 처음 설정"] = "New party frames · key dispel · click spells · first-time setup"
E["반투명 칸 + 직업 아이콘 배경 · 늘 5인 · 탱 → 딜 → 힐 순서 · 칸에 올리고 키 하나로 해제 (전투 밖은 알아서) · 클릭 / 키로 힐 · 버프 · 단축키 창 (진짜 칸으로 시험) · 처음 파티 3단계 설정 · 칸 위에선 단축바 도움 주문도 그 파티원에게 · BiS 던전 이름 · 경로 지도 정리"] =
    "Translucent frames with class-icon background · always 5 · tank → dps → healer · hover and press one key to dispel (auto out of combat) · heals & buffs on clicks / keys · keybind window (test on real frames) · 3-step first-party setup · action-bar helpful spells go to the hovered member · BiS dungeon names · route map cleanup"
E["파티 칸 오류 고침"] = "Party frame fix"
E["단축바 · 키를 바꾸거나 파티를 맺을 때 나던 오류 고침 · 칸 위 단축바 도움 주문이 마우스 올린 파티원에게 제대로"] = "Fixed an error when changing action bars or keys or forming a group · helpful action-bar spells now reliably go to the hovered member"
E["Questie 추적창이 안 보이던 것 고침"] = "Fixed Questie tracker not showing"
E["Questie 설정에서 추적창을 켜면 르엘도 Questie 목록으로 (블리자드 목록 숨김) · 처음 설치 땐 Questie 설정 그대로 · 목록 바꿀 때 다시 불러오기 확인 창"] = "Turning on Questie's tracker now switches Leel to the Questie list (Blizzard's list hidden) · first install keeps Questie's setting · confirm /reload when switching lists"

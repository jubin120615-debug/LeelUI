-- LeelUI / Locale_en_misc2.lua
-- 영어 번역: 비행 도우미 · 주사위 · 메신저 · 가방 · 창고 · 퀘스트 자동 · BiS 세트 이름 등

local _, ns = ...
local E, P, F = ns.EN, ns.EN_PAT, ns.EN_FRAG

-- BiS 세트 이름 (" · " 마디마다 찾아요)
E["사전 레이드"] = "Pre-raid"; E["싸게"] = "Budget"; E["60레벨"] = "Level 60"; E["공격적"] = "Offensive"; E["균형"] = "Balanced"
E["절단"] = "Mutilate"; E["출혈"] = "Hemorrhage"; E["기습"] = "Ambush"; E["사악한 일격"] = "Sinister Strike"; E["신성 충격"] = "Holy Shock"
E["분노 양손"] = "Fury 2H"; E["고통 (Wrack)"] = "Affliction (Wrack)"
E["악마 (암흑 낙인)"] = "Demonology (Shadow)"; E["악마 (화염 낙인)"] = "Demonology (Fire)"

-- 비행 도우미 (TaxiHelp)
E["|cfff2b3c2[르엘 비행]|r "] = "|cfff2b3c2[Leel Flight]|r "; E["|cfff2b3c2[르엘]|r "] = "|cfff2b3c2[Leel]|r "
E["비행 지도 (시험)"] = "Flight map (test)"; E["진단"] = "Diagnostics"
E["대륙을 못 찾았어요"] = "Couldn't find the continent"
E["이 대륙 비행 지점을 못 찾았어요 · 비행 조련사 지도를 한 번 열면 저장돼요"] = "No flight points found for this continent · open a flight master map once to save them"
E["시험 모드: 마지막으로 연 비행 지도로 보여요 · 창을 닫으면 끝나요"] = "Test mode: showing the last flight map you opened · ends when you close the window"
E["시험 모드: 세계 지도의 비행 지점으로 어림해요 (경유지 없이 곧장) · 창을 닫으면 끝나요"] = "Test mode: estimating from world map flight points (direct, no stops) · ends when you close the window"
E["시험 모드라 실제로 날지는 않아요"] = "Test mode · you won't actually fly"
E["전투 중에는 시험할 수 없어요"] = "Can't test in combat"; E["위치 없음"] = "No location"
F[" 반납"] = " turn-in"; F[" 퀘"] = " quest"; F["퀘 지역 "] = "Quest zone "; F["대륙 지도 "] = "Continent map "
F[" · 지점 있음"] = " · has flight point"; F[" · 아는 지점 "] = " · known points "
E["가시덤불 골짜기"] = "Stranglethorn Vale"; E["강물터"] = "Riverglade"; E["그늘숲"] = "Duskwood"; E["그롬골"] = "Grom'gol"
E["그롬골 비행선 (언더시티행)"] = "Grom'gol zeppelin (to Undercity)"; E["그롬골 비행선 (오그리마행)"] = "Grom'gol zeppelin (to Orgrimmar)"
E["돌발톱 산맥"] = "Stonetalon Mountains"; E["동부 내륙지"] = "The Hinterlands"; E["듀로타"] = "Durotar"
E["루테란 마을"] = "Rut'theran Village"; E["루테란 마을 배"] = "Rut'theran Village boat"; E["먼지진흙 습지대"] = "Dustwallow Marsh"
E["멀고어"] = "Mulgore"; E["메네실 배 (사우스쇼어행)"] = "Menethil boat (to Southshore)"; E["메네실 배 (테라모어행)"] = "Menethil boat (to Theramore)"
E["메네실 항구"] = "Menethil Harbor"; E["모단 호수"] = "Loch Modan"; E["무법항"] = "Booty Bay"; E["버섯구름 봉우리"] = "Thousand Needles"
E["불타는 평원"] = "Burning Steppes"; E["붉은마루 산맥"] = "Redridge Mountains"; E["사우스쇼어"] = "Southshore"; E["사우스쇼어 배"] = "Southshore boat"
E["스톰윈드 항구"] = "Stormwind Harbor"; E["스톰윈드 항구 배"] = "Stormwind Harbor boat"; E["실리더스"] = "Silithus"; E["아우버다인"] = "Auberdine"
E["아우버다인 배 (루테란행)"] = "Auberdine boat (to Rut'theran)"; E["아우버다인 배 (메네실행)"] = "Auberdine boat (to Menethil)"; E["아우버다인 배 (스톰윈드행)"] = "Auberdine boat (to Stormwind)"
E["아즈샤라"] = "Azshara"; E["악령의 숲"] = "Felwood"; E["알터랙 산맥"] = "Alterac Mountains"; E["어둠의 해안"] = "Darkshore"; E["언더시티"] = "Undercity"
E["언더시티 비행선 (그롬골행)"] = "Undercity zeppelin (to Grom'gol)"; E["언더시티 비행선 (오그리마행)"] = "Undercity zeppelin (to Orgrimmar)"
E["여명의 설원"] = "Winterspring"; E["오그리마 비행선 (그롬골행)"] = "Orgrimmar zeppelin (to Grom'gol)"; E["오그리마 비행선 (언더시티행)"] = "Orgrimmar zeppelin (to Undercity)"
E["운고로 분화구"] = "Un'Goro Crater"; E["잊혀진 해안"] = "The Forgotten Coast"; E["잊혀진 해안 배"] = "Forgotten Coast boat"; E["저습지"] = "Wetlands"
E["저주받은 땅"] = "Blasted Lands"; E["죽음의 고개"] = "Deadwind Pass"; E["증기바퀴 항구"] = "Steamwheedle Port"; E["증기바퀴 항구 배"] = "Steamwheedle Port boat"
E["테라모어"] = "Theramore"; E["텔드랏실"] = "Teldrassil"; E["톱니항"] = "Ratchet"; E["파우더퓨즈 항구"] = "Powderfuse Harbor"; E["파우더퓨즈 항구 배"] = "Powderfuse Harbor boat"
E["페더문 배"] = "Feathermoon boat"; E["페더문 요새"] = "Feathermoon Stronghold"; E["하이잘 산"] = "Mount Hyjal"; E["힐스브래드 구릉지"] = "Hillsbrad Foothills"
E["그롬골 (가시덤불 골짜기)"] = "Grom'gol (Stranglethorn Vale)"; E["오그리마 (듀로타)"] = "Orgrimmar (Durotar)"
E["크로스로드 (불모의 땅)"] = "Crossroads (The Barrens)"; E["톱니항 (불모의 땅)"] = "Ratchet (The Barrens)"

-- 주사위 (Roll)
E["● 양손 무기를 들고 있어 비교가 어려워요"] = "● Hard to compare with a two-hander equipped"
E["● 못 껴요"] = "● Can't wear"; E["● 입찰할 수 없는 템이에요"] = "● You can't bid on this item"; E["● 템 정보를 받는 중…"] = "● Loading item info…"
P[#P + 1] = { "^▲ (.+) 칸이 비어 있어요 · 바로 끼자$", "▲ Your %1 slot is empty · equip it!" }
P[#P + 1] = { "^● (.+)에겐 쓸 능력치가 없어요$", "● No useful stats for %1" }
P[#P + 1] = { "^(|c%x+)(.-)|r 님을 블랙리스트에 넣었어요%.(.*)$", "Added %1%2|r to the blacklist.%3" }
P[#P + 1] = { "^|cffff6b7f주의|r (.-) 님은 블랙리스트예요(.*)$", "|cffff6b7fCaution|r %1 is on your blacklist%2" }
P[#P + 1] = { "^(%d+)번째 만남$", "Met %1 times" }
P[#P + 1] = { "^메모: (.-) · (%d+)번째 만남$", "Note: %1 · met %2 times" }
P[#P + 1] = { "^끌기: 옮기기 · Shift %+ 휠: 크기 %((%d+)%%%)$", "Drag: move · Shift + wheel: size (%1%%)" }
E["|cff%s%s|r 님은 블랙리스트예요"] = "|cff%s%s|r is on your blacklist"
F[" 넣음 · 같이 만남 "] = " added · met "; F[" · 같이 만남 "] = " · met "; F["\n같이 만남 "] = "\nmet "
F["메모: "] = "Note: "; F["다른 사람 몫"] = "for others"; F[" 몫"] = " (theirs)"
E["블랙리스트 창에서 봐요"] = "See the blacklist window"
E["마우스 아래에 창이 없어요 (게임 화면이 클릭을 받는 상태)"] = "No frame under the mouse (the game world gets the click)"
E["화면을 덮는 투명한 창은 없어요"] = "No transparent frame covering the screen"

-- 메신저
E["%s님이 파티에 초대했어요"] = "%s invited you to a group"; E["%s에게…"] = "To %s…"
E["(전투 중 받은 말이라 여기선 못 읽어요 · 채팅창에서 봐 주세요)"] = "(Received in combat, can't be read here · check the chat window)"
E["|cfff2b3c2[르엘 귓말]|r 시험 귓말을 넣었어요. 채팅창 위 얼굴을 눌러 보세요. (시험 상대에겐 실제로 보내지 않아요)"] = "|cfff2b3c2[Leel Whisper]|r Added a test whisper. Click the face above chat. (Nothing is really sent to the test partner)"
E["고정 풀기"] = "Unpin"; E["맨 앞에 고정"] = "Pin to top"; E["대화 지우기"] = "Delete chat"
E["받는 사람을 먼저 골라요"] = "Pick a recipient first"; E["안 보내짐"] = "Not sent"
E["어제"] = "Yesterday"; E["오늘"] = "Today"; E["접속 중"] = "Online"
E["왼쪽 얼굴을 고르거나\n귓말이 오면 여기 나와요"] = "Pick a face on the left,\nor new whispers appear here"
E["위에 %d줄 더 · 휠"] = "%d more lines above · scroll"; E["이름 · 말 찾기"] = "Search names · messages"
E["지금 바빠요. 조금 뒤에 답할게요!"] = "I'm busy right now, I'll reply soon!"
E["지금 접속해 있지 않아요"] = "Not online right now"; E["친구 추가"] = "Add friend"; E["파티 초대"] = "Invite to group"
E["르엘토끼-시험"] = "LeelBunny-Test"; E["감사합니다!"] = "Thank you!"; E["잠시만요"] = "One sec"; E["지금 사냥 중이에요"] = "Out hunting right now"
E["안녕하세요! 스트라솔름 같이 가실래요?"] = "Hi! Want to run Stratholme together?"; E["좋아요 힐러 있어요?"] = "Sure, got a healer?"
E["제가 힐이요 ㅎㅎ |cffa335ee|Hitem:13335::::::::60:::::::::|h[남작의 유언]|h|r 노려요"] = "I'm healing haha, going for |cffa335ee|Hitem:13335::::::::60:::::::::|h[Deathcharger's Reins]|h|r"

-- 가방 · 창고
E["|cfff2b3c2[르엘 가방]|r "] = "|cfff2b3c2[Leel Bags]|r "; E["|cfff2b3c2[르엘 가방]|r 퀘스트 템 점검"] = "|cfff2b3c2[Leel Bags]|r Quest item check"
E["|cfff2b3c2가방|r  남은 칸 "] = "|cfff2b3c2Bags|r  free slots "; E["|cffff6b7a버려도 됨|r"] = "|cffff6b7aSafe to delete|r"
E["남김"] = "Keep"; E["다른 템 보기  "] = "Other items  "; E["버려도 되는 것 %d개"] = "%d safe to delete"
E["버렸어요  "] = "Deleted  "; E["잠갔어요  "] = "Locked  "; E["없음 (시작 퀘스트만 봐요)"] = "None (only quest starters count)"
E["르엘 창고"] = "Leel Stash"; E["|cfff2b3c2[르엘 창고]|r "] = "|cfff2b3c2[Leel Stash]|r "
E["가방 "] = "Bags "; E["보낼 칸 "] = "Slots to send "; E["열림"] = "Open"; E["닫힘"] = "Closed"; E["(켬)"] = "(on)"; E["켜짐 "] = "On "
F[" (은행 기록 있음)"] = " (bank recorded)"; F[" · 기록된 캐릭 "] = " · recorded chars "; F[" · 나 "] = " · me "
F[" · 우편함 "] = " · mailbox "; F[" · 창고 "] = " · stash "; F["칸 · 귀속 "] = " slots · bound "
P[#P + 1] = { "^(.+)에게 보낼 것$", "To send to %1" }
P[#P + 1] = { "^(.+)으로 접속 → 우편함 '모두 받기'$", "Log in as %1 → mailbox 'Open All'" }
P[#P + 1] = { "^(.+)으로 한 번 접속$", "Log in once as %1" }
E["이 캐릭이 창고예요 → 우편함에서 '모두 받기'"] = "This character is the stash → 'Open All' at the mailbox"

-- 퀘스트 자동
E["|cfff2b3c2[르엘 퀘스트 자동]|r "] = "|cfff2b3c2[Leel Quest Auto]|r "
E["\"자동 수락\"이 꺼져 있어요 · 허브 > 퀘스트 자동"] = "\"Auto accept\" is off · Hub > Quest Auto"
E["게임이 자동 받기를 막았어요: "] = "The game blocked auto accept: "
E["정예 · 파티 퀘는 직접 받게 해 두었어요"] = "Elite and group quests are left for you to accept"
E["파티원이 나눈 퀘는 직접 받게 해 두었어요"] = "Quests shared by party members are left for you to accept"
E["회색 퀘(경험치 적음)라 안 받았어요 · 허브 > 퀘스트 자동에서 바꿀 수 있어요"] = "Skipped a grey quest (low XP) · change it in Hub > Quest Auto"
P[#P + 1] = { "^(.+) 키를 누르고 있어서 이번엔 쉬었어요$", "Skipped this time because %1 was held" }

-- 미니맵 · 기타
E["Shift+좌클릭: 채집 · 채광 모드 끄기"] = "Shift+click: Gathering mode off"; E["Shift+좌클릭: 채집 · 채광 모드 켜기"] = "Shift+click: Gathering mode on"
E["채집 · 채광 모드 끄기"] = "Gathering mode off"; E["채집 · 채광 모드 켜기"] = "Gathering mode on"
E["르엘: 왼쪽 클릭 = 퀘스티 설정 · Shift+왼쪽 = 내 여정"] = "Leel: left-click = Questie settings · Shift+left = my journey"
E["미니맵 꾸미기 오류: "] = "Minimap skin error: "; E["미니맵 아이콘 오류: "] = "Minimap icon error: "
E["보낼 곳: 유튜브 @채채TV_2 커뮤니티 · 허브 아래 \"르엘 소통방\""] = "Send to: YouTube @채채TV_2 community · \"Leel Lounge\" at the bottom of the Hub"
E["전투 중 차단"] = "Blocked in combat"; E["금지"] = "Forbidden"
P[#P + 1] = { "^(.+): 이번엔 상점 토끼가 쉬어요%.$", "%1: the shop bunny is taking a break this time." }
E["대상 이름표 없음"] = "No target nameplate"
E["르엘 이름표가 하나도 없어요 (르엘 이름표가 켜져 있어야 해요)"] = "No Leel nameplates (Leel nameplates must be on)"
E["디버프 줄을 못 찾았어요"] = "Couldn't find the debuff row"
E["보이는 디버프 칸이 없어요 (대상에 내 디버프를 걸고 해 보세요)"] = "No visible debuff slots (put one of your debuffs on the target and try again)"
E["세트 고치기: 아래 세트 이름 오른쪽 클릭 · /르엘토템"] = "Edit sets: right-click a set name below · /르엘토템"
E["켬 · Alt+클릭으로 따라가 보세요"] = "On · try Alt+click to follow"
E["|cfff2b3c2[르엘 펫]|r "] = "|cfff2b3c2[Leel Pet]|r "; E["충성도: "] = "Loyalty: "
E["|cfff2b3c2[토템]|r 기록을 지웠어요"] = "|cfff2b3c2[Totem]|r Log cleared"
E["말풍선 목록 못 읽음"] = "Can't read bubble list"; E["다른 탭 "] = "Other tab "; E["새 글 "] = "New "; E["지금 말풍선 "] = "Bubbles now "
E["개 ↓"] = " ↓"
E["|cfff2b3c2[르엘 액션바]|r "] = "|cfff2b3c2[Leel Action Bars]|r "; E["메뉴 버튼 "] = "Menu buttons "; E["둥둥"] = "Bobbing"
E["|cfff2b3c2[르엘 버프]|r "] = "|cfff2b3c2[Leel Buffs]|r "; E["|cfff2b3c2[르엘 오라]|r "] = "|cfff2b3c2[Leel Auras]|r "
E["|cfff2b3c2[르엘 말풍선]|r "] = "|cfff2b3c2[Leel Bubbles]|r "; E["|cfff2b3c2[르엘 징]|r "] = "|cfff2b3c2[Leel Marks]|r "
E["경매장 단추 오류: "] = "Auction button error: "; E["단추 오류: "] = "Button error: "
E["가죽 벗기는 칼"] = "Skinning Knife"; E["곡괭이"] = "Mining Pick"; E["낚싯대"] = "Fishing Pole"; E["대장장이 망치"] = "Blacksmith Hammer"
E["무두질 칼"] = "Skinning Knife"; E["스패너"] = "Arclight Spanner"; E["마법막대"] = "Rod"
E["오른쪽 클릭 = 새 판 (잡은 표시 지우기)"] = "Right-click = new run (clear kill marks)"
E["새 판으로 시작해요 · 잡은 표시를 지웠어요"] = "Starting a new run · kill marks cleared"
-- 르엘 타이머
E["르엘 타이머"] = "Leel Timers"; E["소환물 · 버프 · 디버프 끝나 가면 카드로"] = "Cards when summons, buffs or debuffs are running out"
E["처음엔 비어 있어요 · 볼 주문 고르기로 내 버프 · 대상에 건 내 디버프를 넣어요 · 매 · 토템 같은 소환물은 소환물 자동을 켜면.\n끝나 가면 오른쪽 아래에 카드가 톡 · 곧 끝나면 빨강 + 두근 · 다시 걸면 카드가 스르륵.\n자리 · 크기 = 이동 모드 (끌기 · 휠) · /르엘타이머 = 볼 주문 고르기 · /르엘타이머 시험"] =
    "Starts empty · use Pick spells to add your buffs and your debuffs on the target · summons like hawks and totems need Auto summons turned on.\nWhen something runs low a card pops up bottom right · red and pulsing when almost gone · recast and the card slides away.\nPosition and size = Move Mode (drag, wheel) · /르엘타이머 = pick spells · /르엘타이머 시험 = test"
E["볼 주문 고르기 (주문책에서 끌어다 놓기)"] = "Pick spells (drag from spellbook)"; E["직업마다 따로 · 처음엔 비어 있어요"] = "Per class · starts empty"
E["소환물 자동 (토템 칸)"] = "Summons automatically (totem slots)"; E["사냥꾼 매 · 주술사 토템 등 초상화 아래 아이콘으로 뜨는 것"] = "Hunter hawks, shaman totems and anything shown under your portrait"
E["카드가 뜨는 때"] = "Card appears at"; E["빨강 · 두근"] = "Red & pulse at"; E["딩"] = "Ding"; E["토끼"] = "Bunny"; E["끄기"] = "Off"
E["쌓이는 방향"] = "Stack direction"; E["자동"] = "Auto"; E["위로"] = "Up"; E["아래로"] = "Down"
E["미리 보기 (8초)"] = "Preview (8 sec)"; E["자리 · 크기 처음대로"] = "Reset position & size"
E["곧 사라져요"] = "Fading soon"; E["다시 거세요"] = "Recast now"; E["첫 번째 매"] = "First hawk"; E["독사 쐐기"] = "Serpent Sting"
E["르엘 타이머 · 볼 주문"] = "Leel Timers · spells"; E["직업마다 따로 · 소환물(토템 칸)은 따로 안 넣어도 자동"] = "Per class · summons (totem slots) are automatic"
E["대상 디버프"] = "Target debuff"; E["내 버프"] = "My buff"; E["+ 주문책에서 주문을 끌어다 놓기"] = "+ Drag a spell from your spellbook"
E["전체"] = E["전체"] or "Whole"; E["남은 시간"] = E["남은 시간"] or "Remaining"

# 빈두 서버

온라인 패치(JSON 데이터), 새 버전 알림, 리더보드(시즌제), 선택 통계를 한 서버에서 처리합니다.
FastAPI + PostgreSQL, Caddy가 HTTPS 인증서를 자동으로 받습니다.

## 처음 설치

서버로 쓸 컴퓨터(VPS 등)에 Docker가 있어야 합니다. 도메인의 DNS A 레코드를 그 서버로 맞춰 두세요.

```sh
git clone https://github.com/lenope1214/Bindu && cd Bindu/server
./setup.sh https://bindu.example.com     # 비밀값·서명 키·게임 접속 설정 생성 (한 번만, Windows는 setup.ps1)
docker compose up -d --build
```

`setup.sh`가 만드는 것:

| 파일 | 내용 | git |
|---|---|---|
| `server/.env` | 관리자 토큰, DB 비밀번호, 판 기록 HMAC 키 | 올리지 않음 |
| `server/keys/patch_private.pem` | 패치 서명 개인키. **잃어버리면 이미 배포한 게임이 새 패치를 못 받음** → 따로 백업 | 올리지 않음 |
| `scripts/online_config.gd` | 서버 주소, 공개키, HMAC 키 (게임에 들어감) | 커밋해서 빌드에 넣기 |

이미 있는 `.env`·키는 덮어쓰지 않으니 다시 실행해도 됩니다(주소만 바꿀 때).
`scripts/online_config.gd`의 `SERVER_URL`이 비어 있으면 게임의 온라인 기능은 모두 꺼집니다.

### 집 PC(Windows) + Cloudflare Tunnel

공유기 포트를 열지 않고, IP가 바뀌어도 동작합니다. PC가 켜져 있어야 접속됩니다.

1. Docker Desktop 설치·실행.
2. 저장소 폴더에서 `powershell -ExecutionPolicy Bypass -File server\setup.ps1 https://bindu.anon-chat.kr -Tunnel`
3. `cd server` 후 `docker compose up -d --build` (Caddy가 80 포트 HTTP로만 받음). 80·8000을 다른 프로그램이 쓰고 있으면 `server/.env`에 `HTTP_PORT=8080`, `API_PORT=8001`처럼 적고 5번의 Service도 그 포트로.
4. Cloudflare 대시보드 → Zero Trust → Networks → Tunnels → Create a tunnel → Cloudflared → 이름 `bindu` → Windows 설치 명령을 관리자 PowerShell에 붙여 넣기.
5. 같은 화면 Public hostname: Subdomain `bindu`, Domain `anon-chat.kr`, Service `HTTP` / `localhost:80`. DNS 레코드는 Cloudflare가 자동으로 만듦.
6. 브라우저에서 `https://bindu.anon-chat.kr/health`가 `{"ok":true}`이면 성공.
7. 만들어진 `scripts/online_config.gd`를 커밋·push하고 게임을 다시 빌드.

로컬 시험(도메인 없이): `./setup.sh http://localhost:8000` 후 `docker compose up -d --build db api`.

### 자동 배포 (집 PC)

main에 `server/` 변경이 올라오면 집 PC가 5분 안에 알아서 다시 띄웁니다.

- 켜기(관리자 PowerShell, 저장소 폴더에서 한 번): `powershell -ExecutionPolicy Bypass -File server\install-autodeploy.ps1`
- 끄기: 같은 명령에 `-Remove`
- 손으로 바로 배포: `powershell -ExecutionPolicy Bypass -File server\deploy.ps1 -Force`
- 기록: `server\deploy.log`

`deploy.ps1`이 하는 일: `git fetch` → `server/`가 바뀌었을 때만 fast-forward 후 `docker compose up -d --build`(이 폴더의 compose 프로젝트만, 다른 프로젝트는 그대로) → `http://127.0.0.1:HTTP_PORT/health`를 90초 확인 → 실패하면 이전 api 이미지로 되돌림(코드 폴더는 새 커밋 그대로, 고친 커밋을 push하면 다시 시도). 이 폴더에 로컬 커밋이나 겹치는 수정이 있으면 건드리지 않고 기록만 남깁니다. Docker Desktop이 켜져 있어야 합니다.

재부팅 뒤 자동으로 다시 올라오게 하려면(한 번만):

1. Docker Desktop 설정 → General → **Start Docker Desktop when you sign in** 켜기. Docker Desktop은 Windows에 로그인해야 켜지므로, 사람 없이 재부팅을 견디려면 Windows 자동 로그인도 켭니다(`netplwiz`).
2. compose의 모든 서비스(db·api·caddy)는 `restart: unless-stopped`라 Docker가 켜지면 같이 올라옵니다. `docker compose down`으로 직접 내린 것은 예외라, 예약 작업이 api가 꺼져 있으면 `docker compose up -d --no-build`로 다시 띄웁니다.
3. 예약 작업 `BinduDeploy`는 5분 반복 + 부팅 2분 뒤 시작 두 가지로 걸립니다. 예전에 켠 PC는 `install-autodeploy.ps1`을 관리자 PowerShell에서 한 번 더 실행해야 부팅 트리거가 붙습니다.
4. Cloudflare Tunnel은 `cloudflared service install`로 설치한 Windows 서비스라 따로 할 일이 없습니다(`Get-Service cloudflared`가 Running·Automatic인지 확인).

## 관리 페이지

`https://도메인/admin` → 오른쪽 위에 `.env`의 `ADMIN_TOKEN`을 넣고 저장.

- **통계**: 특성·카드별 나온 횟수, 선택률, 고른 판의 평균 도달 웨이브 / 판이 끝났을 때 들어 있던 속성·공격방식·강화·연계의 비율, 평균 레벨, 평균 피해 몫 / 규칙 버전별 평균 웨이브 / 웨이브 분포. 규칙·맵·게임 버전·패치·기간으로 거르고 CSV로 내려받기.
  - 밸런스 표(선택률·구성·피해 출처·규칙·모드와 위 요약 숫자)는 **5웨이브 이상 간 판만** 셉니다. 그 전에 끝난 판은 지우지 않고 "이탈" 표(끝난 웨이브별 판 수·비율·기기 수, 이탈 CSV)로만 봅니다. 기본값은 환경 변수 `STATS_MIN_WAVE`(기본 5), 관리 페이지 "최소 웨이브" 칸이나 API `min_wave`로 그때그때 바꿀 수 있습니다(0이면 모든 판). 웨이브 분포 표는 모든 판.
- **패치**: JSON을 붙여 넣고 올리면 서버가 서명해서 배포. 켜기·끄기, 게임 버전 범위, "새 시즌 시작".
- **새 버전**: 플랫폼별 최신 버전과 배포 URL. 설치 버전보다 높으면 시작 화면에 [업데이트] 버튼을 띄움. Windows·macOS는 게임 안 업데이트(아래), 나머지는 배포 페이지로 이동.
- **판 기록**: 검증에 걸린 기록 보기, 리더보드에서 빼기, 기기 차단.

## 빌드 내려받기 (새 버전 알림)

`server/downloads/`에 빌드 파일을 넣으면 `https://도메인/download/파일이름`으로 받을 수 있습니다.
자동 업데이트용 파일은 버전별 경로로 보관하세요. 같은 URL의 파일을 덮어쓰면 등록된 해시와 달라질 수 있습니다.
관리 페이지 "새 버전" 탭에 플랫폼별 버전과 주소를 적습니다:

| 플랫폼 | 주소 |
|---|---|
| windows | `https://github.com/lenope1214/Bindu/releases/download/vX.Y.Z/Bindu-windows.zip` |
| macos | `https://github.com/lenope1214/Bindu/releases/download/vX.Y.Z/Bindu-macos.zip` |
| android | `https://play.google.com/store/apps/details?id=kr.chat.anon.bindu` |
| ios | App Store 앱 페이지 또는 `https://testflight.apple.com/join/초대코드` |

### Windows·macOS 게임 안 업데이트

`PUT /admin/releases/windows` 또는 `/admin/releases/macos`에 `sha256`을 안 주면 서버가 그 URL의 zip을 받아 해시·크기를 계산해 저장합니다(못 받으면 422, 이전 값 그대로).
`/v1/boot`는 `latest`에 `sha256`·`size`·`sig`(패치와 같은 키로 `bindu-release|플랫폼|버전|URL|해시|크기`에 서명)를 붙이고,
게임(scripts/updater.gd)은 서명이 맞을 때만 앱 안 업데이트를 실행합니다. ZIP 해시·크기를 확인한 뒤 Windows는 EXE를, macOS는 검증한 `.app` 전체를 교체합니다.

- URL은 **버전이 든 주소**(`https://github.com/lenope1214/Bindu/releases/download/vX.Y.Z/Bindu-windows.zip`)를 쓰세요. `latest/download`나 `/download/` 덮어쓰기 주소는 서버 등록 전에 파일이 먼저 바뀌면 해시가 안 맞아 업데이트가 실패합니다(게임은 원래 버전 그대로 두고 [직접 받기]로 바꿈).
- `url`을 비우면 지난번 주소를 그대로 쓰고 해시는 다시 계산합니다. zip을 새로 올렸으면 버전을 그대로 두고 다시 PUT하면 해시가 갱신됩니다.
- 서명 호환 점검: `godot --headless --path . -s tools/update_check.gd -- 공개키.pem 서명 zip 해시 크기`
- 실패하면 기존 앱을 유지하고 [업데이트]를 다시 눌러 같은 릴리스를 재시도합니다. 새 버전 번호·변경 내용은 버튼 툴팁과 패치노트에 표시합니다.
- 다운로드 폴더 등 **현재 사용자에게 쓰기 권한이 있는 폴더**에서 실행하세요. `Program Files`처럼 쓰기 권한이 없는 위치에서는 자동 교체할 수 없습니다.

### 플랫폼별 범위

- Windows: 현재 단일 EXE 빌드에서 다운로드·서명/해시 검증·교체·재실행 지원. 최신 버전이면 버튼을 숨깁니다. 서버가 버전·URL만 반환하거나 별도 PCK 빌드이면 배포 페이지로 이동합니다.
- macOS: `build_macos.command`로 만든 독립 배포 `.app`은 [업데이트]로 다운로드·검증·전체 앱 교체·재시작합니다. Sparkle 없이 내장 보조 프로그램을 사용합니다. 코드 서명과 기존 Developer ID Team ID를 검증하고 새 앱의 시작 확인이 없으면 이전 앱으로 복구합니다. 쓰기 가능한 설치 폴더가 필요하며 DMG·App Translocation에서는 앱을 설치 폴더로 옮겨야 합니다. 개발용 `run_mac.command`는 기존의 main 소스 실행 방식을 유지합니다.
- Android: 현재 [업데이트]는 Google Play 앱 페이지를 엽니다. 앱 내부 설치 흐름까지 제공하려면 [Google Play In-App Updates](https://developer.android.com/guide/playcore/in-app-updates)를 Godot Android 플러그인으로 연동해야 합니다. 직접 설치 APK는 별도의 패키지 설치 흐름과 사용자 승인이 필요합니다.
- iOS: 현재 [업데이트]는 App Store 또는 TestFlight로 이동합니다. 일반 App Store 배포 앱의 실행 파일·기능 코드를 자체 서버에서 받아 바꾸는 방식은 [Apple 심사 지침 2.5.2](https://developer.apple.com/app-store/review/guidelines/#software-requirements)에 맞지 않습니다. 사용자가 앱을 삭제할 필요 없이 App Store/TestFlight에서 업데이트합니다.

릴리스는 실제 설치 가능한 파일/스토어 버전이 준비된 뒤 해당 플랫폼에 등록하세요. 앱 버전은 새 릴리스보다 낮아야 알림이 나옵니다. TestFlight 설치 빌드 번호만 바뀌고 Godot `application/config/version`이 같으면 현재 비교 방식에서는 버튼이 나타나지 않습니다.

## 패치 JSON

게임을 켤 때 받아서 **다음 판부터** 적용됩니다(판 도중에 수치가 바뀌지 않음). 오프라인이면 지난번에 받은 패치를 씁니다.
코드가 바뀌는 변경은 패치로 못 하고 새 빌드가 필요합니다(iOS 심사 규정).

```json
{
  "rules": {
    "all": {"orb_hp": 1.05},
    "1": {"max_mod": 4, "hp_growth": 1.06},
    "4": {"orb_mul": 1.3}
  },
  "rules_desc": {"1": "속성 3종 · 강화 종류별 4개 · 11웨이브부터 체력 +6%씩"},
  "perks": {"power": 0.18, "slow": 0.1},
  "perk_desc": {"power": "모든 피해 +18%", "slow": "모든 구체 이동 속도 -10%"},
  "cards": {"elem": 0.42, "pat": 0.25, "mod": 0.23, "link": 0.10, "lv2_base": 0.2, "lv2_wave": 0.02, "lv2_max": 0.5},
  "elem_dmg": {"electric": 0.9, "water": 1.1},
  "pat_dmg": {"laser": 1.15},
  "message": "시즌 2 시작! 전기 하향, 물 상향"
}
```

| 키 | 뜻 (기본값) |
|---|---|
| `rules.all` / `rules."N"` | 규칙 버전 N 값 덮어쓰기. `all`이 먼저, 버전별이 나중. `max_elems`, `max_mod`, `mod_total`(한 오브젝트 강화 합계, 랭크 12), `crowd_log`(오브젝트 수 보너스 계수 0.10: 피해 x(1 + 값 x ln(오브젝트 수)). 예전 `crowd`는 무시), `pincer_frac`(협공 폭발, 최대 체력 대비 0.10), `orb_mul`, `tax_step`, `mod_decay`(true/false), `picks`, `hp_growth`, `resist_from`, `sturdy_from`, `orb_hp`(구체 체력 배율 1.0). 조합 효율 조정(0.5.3, `Rules.TUNE`): `elem_cap`(같은 속성 최대 레벨 5, 정원 제외)·`wood_cap`(나무 부가효과 세는 최대 레벨 5), `wind_buff`(0.08), `mod_fix`(강화 보정표 세기 1, 0=끔), `clock_dmg`(시계침 0.9), `vortex_dmg`(블랙홀 중력 우물 안 초당 0.4)·`vortex_end`(붕괴 1.5)·`well_range`(우물 떨어뜨리는 사거리 450)·`well_life`(4초)·`well_pull`(끌기 90)·`well_core`(가운데 느려지는 둘레 40)·`well_absorb`(남의 피해 모으는 비율 0.2)·`well_absorb_lv`(공격방식 레벨마다 0.03), `gust_push_lv`(돌풍 미는 힘 최대 레벨 2), `sound_cd`(울림 음파 다시 터지는 간격 1.0초), `sound_pulse`(울림 음파 피해 1.2), `wall_dmg`(벽 초당 3.5)·`wall_hp`(바위 내구/레벨 12)·`wall_drain`(구체 하나가 초당 깎는 내구 1.5, 보스 x3)·`wall_r`(바위 반지름 32)·`wall_iv`(세우는 간격 3.5초)·`wall_break`(무너질 때 둘레 피해 2.0). 판마다 다른 흐름(0.6.0 시험, `scripts/vary.gd`): `vary_on`(1, 0=끔), `vary_seal_elem`(3)·`vary_seal_pat`(4)·`vary_seal_link`(1), `vary_event_every`(10), `vary_event_k`(0.4, 도파민 x1.5) (적응 구체 `vary_adapt_*`는 2026-12-14에 뺌). 협동 짧은 판(0.7.1): `coop_orb_per`(한 사람당 구체 수 +0.6), `coop_hp_per`(한 사람당 구체 체력 +0.5), `coop_ramp`(웨이브마다 구체 체력 x1.18). 멀티 잠수·대결(다음 버전): `mp_wait`(45초)·`mp_wait_force`(15초)·`mp_afk_after`(2번), `vs_idle`(90초)·`vs_idle_out`(3번), `vs_send3`(0.7)·`vs_send4`(0.5)·`vs_recv_cap`(1.5). 멀티 난이도(0.7.4): `mp_core`(대결·협동 중앙 체력 x1.3), `vs_hp`(대결 구체 체력 x0.7), `vs_spd`(대결 구체 속도 x1.0). 후반 곡선(다음 버전): `hp_late_from`(150)·`hp_growth_late`(1.03), `orb_n_cap_w`(구체 수가 멈추는 웨이브 150, 넘는 몫은 체력으로), `orb_spd_cap_w`(속도가 멈추는 웨이브 24). 후반 구체(다음 버전): `late_blink_from`(100)·`late_armor_from`(175)·`late_heal_from`(250)·`late_phase_from`(350)·`late_devour_from`(500), `late_share`(0.08)·`late_share_step`(10웨이브마다 0.01)·`late_share_max`(0.2), `late_blink_iv`(3.5초)·`late_blink_dist`(90), `late_armor`(구체 체력 대비 0.04)·`late_armor_break`(0.02)·`late_armor_floor`(0.5)·`late_armor_min`(0.3), `late_heal_iv`(2.5초)·`late_heal_r`(120)·`late_heal`(0.06)·`late_heal_max`(웨이브당 4), `late_phase_on`(2.5초)·`late_phase_off`(1.5초)·`late_phase_dmg`(0.3), `late_devour_n`(2)·`late_devour_take`(0.5)·`late_devour_core`(5). 중앙 기술(다음 버전, `scripts/skill.gd`): `skill_on`(1, 0=끔), `skill_focus_t`(6초)·`skill_focus_spd`(x2)·`skill_focus_cd`(25초), `skill_hold_r`(120)·`skill_hold_t`(2초)·`skill_hold_cd`(30초), `skill_brand_r`(150)·`skill_brand_amp`(0.3)·`skill_brand_t`(5초)·`skill_brand_cd`(20초), `skill_cool_perk`(빠른 손 0.2). 방해 구체(다음 버전): `jam_on`(1), `jam_shade_from`(20)·`jam_leech_from`(30)·`jam_seeker_from`(40), `jam_share`(0.05)·`jam_share_step`(10웨이브마다 0.01)·`jam_share_max`(0.12), `jam_shade_r`(80)·`jam_shade_t`(1.5초), `jam_imm`(멈춘 뒤 면역 4초), `jam_leech`(겹당 공속 -0.05)·`jam_leech_max`(5)·`jam_leech_t`(4초)·`jam_leech_free`(풀어 주는 거리 300), `jam_seek_t`(3초)·`jam_seek_spd`(x1.15). 기맥(다음 버전): `ley_on`(1), `ley_n`(3), `ley_r`(40), `ley_dmg`(0.15) |
| `rules` 오브젝트 수치 (0.5.4, `Rules.STAT`) | 같은 `rules.all`/`rules."N"` 안에 넣는다. 값은 배율이 아니라 그 수치 자체(괄호 안이 지금 값). 카드·정보창 설명 글도 이 값으로 바뀜. **공격방식별** `dmg_<id>`(피해 배율 1, 반응 피해 제외)·`spd_<id>`(공격 속도 배율 1, 반응 제외)·`range_<id>`(사거리 배율 1. 관통 연사·파편탄·철구·레이저는 화면 끝까지라 효과 없음, 블랙홀은 중력 우물을 떨어뜨리는 사거리로), id: shot spray thorn stream chain gust shard wall vortex laser lob iron sonic clock wisp eclipse path. 일식은 `eclipse_fx`(실리는 효과 비율 0.6)·`eclipse_gap`(일식 오브젝트끼리 간격 0.6초). **레벨·피해**: `lv_dmg`(공격방식 레벨마다 피해 +0.5)·`lv_spd`(공격 속도 +0.2)·`lv_reach`(사거리 +0.1), `dmg_base`(기본 피해 배율 2.1), `dmg_sum`(속성 레벨 합 1마다 피해 +0.35), `shot_range`(직선탄 피해 감소 시작 거리 400)·`shot_range_lv`(레벨 합마다 +50), `far_len`(직선탄·돌풍·물줄기·연쇄 번개가 감소 시작 거리를 넘어 피해가 줄어드는 거리 400)·`far_min`(감소 하한 0.5), `laser_w`(레이저 판정 반폭 21px, 크기 강화 곱. 빛줄기 두께도 같이). **강화**: `multi_dmg`(다중 발사 한 발 0.55)·`multi_decay`(0.15)·`multi_angle`(0.22라디안), `split_ch`(분열 확률 0.12/개)·`split_max`(0.6)·`split_dmg`(파편 피해 0.5), `size_k`(크기 0.12/개)·`size_dmg`(0.04), `rapid_k`(속사 0.1/개), `pierce_hit`(뚫은 탄 피해 0.5)·`pierce_dmg`(탄 아닌 공격 0.06)·`pierce_shield`(탄 아닌 공격이 보호막을 더 깎는 몫 0.25/개)·`pierce_armor`(탄 아닌 공격에 갑옷이 빼는 피해 −0.2/개), `bounce_hit`(튕긴 탄 0.4)·`bounce_iv`(탄 아닌 공격의 튕김 탄 간격 0.8초), `gust_gap`(돌풍 다중 발사 옆 간격 45), `homing_k`(유도 휘는 힘 0.8)·`homing_fade`(휜 90도마다 피해 -0.15)·`homing_fade_min`(0.55)·`wisp_fade_from`(혼불 감쇠 시작 2초)·`wisp_fade`(초당 -0.12)·`wisp_fade_min`(0.5), `dice_mid`·`dice_top`. **속성 부가효과**(레벨마다): `fire_dps` 1.0·`fire_t` 2, `poison_dps` 0.6·`poison_t` 4, `wood_dmg` 0.16, `water_slow` 0.85(낮을수록 느림)·`water_lv` 0.03·`water_t` 0.8, `elec_ch` 0.3·`elec_dmg` 0.4, `wind_buff` 0.08·`wind_range` 240, `ice_chill` 0.6, `earth_ch` 0.14·`earth_max` 0.7·`earth_t` 0.8, `dark_vuln` 0.2·`dark_lv` 0.04·`dark_t` 2, `light_ch` 0.12·`light_max` 0.6·`light_mul` 2, `metal_dmg` 0.08(맞힌 피해 배율)·`metal_stagger` 4, `sound_t` 3, `time_base` 0.15·`time_lv` 0.05·`time_max` 0.4·`time_t` 2, `soul_t` 3·`soul_base` 0.2·`soul_lv` 0.08·`soul_max` 0.6. **연계**: `reso_k` 0.12·`reso_r` 150, `pincer_t` 3·`pincer_cd` 1.5(세기는 `pincer_frac`). **발동**: `trig_max` 5, `echo_n` 3·`echo_dmg` 0.8·`echo_cd` 0.5, `van_hp` 0.7·`van_mul` 1.4·`van_add` 0.15(선봉: 체력 이 비율 이상 구체 피해), `charge_r` 220·`charge_k` 1(축적 강타 표 배율), `third_k` 1·`third_size` 1.3, `finish_hp` 0.3·`finish_mul` 1.6·`finish_add` 0.3, `answer_r` 220·`answer_cd` 0.6·`answer_dmg` 0.6·`answer_add` 0.15. **별**: `star_r` 220·`star_take` 0.1·`star_lv` 0.03·`star_self` 0.2·`star_pure` 1.5, `planet_take` 0.45(내 속성 몫)·`planet_lv` 0.045(별 레벨마다)·`planet_other` 0.05(다른 속성 몫)·`planet_self` 0.3(자기 피해)·`planet_mul` 0.85(행성 초신성 피해)·`planet_max` 3·`star_max` 3(별·행성 합친 수), `star_need` 8(웨이브 구체 체력 x)·`star_mul` 3·`star_boss_cap` 0.15(초신성 한 번이 보스에게 주는 피해 상한, 보스 최대 체력 비율). **특징 공유**(2026-11-03): `share_mul`(모든 특징 세기 1.5), `share_<속성>`(특징마다 세기, 기본 불 0.8·전기 0.8·금속 0.7·독 0.9·시간 0.9·땅 1.1·빛 1.1·어둠 1.2·나머지 1, 영혼은 없음), 특징 상수는 `Share.<이름>`(예: `Share.FIRE_F`). 모르는 키·숫자 아닌 값은 무시, 음수는 0. 점검: `tools/patch_keys_check.gd`. 관리 화면 [패치] 탭이 이 키 전부(묶음·설명·기본값, `server/app/rule_keys.json`, `GET /admin/rule_keys`)를 게임 코드 클래스별 하위 탭(오브젝트·반응·카드·구체·중앙 기술·맵·판 흐름·멀티)에 나눠 보여 주고 새 값을 넣으면 패치 JSON에 들어감. 설명·묶음은 scripts/rules.gd TUNE·STAT의 줄 끝 주석·묶음 주석에서 오니 키를 추가·바꾸면 `tools/run.sh rulekeys`로 다시 만듦(check가 같은지 검사). 하위 탭 나누기와 rules 밖 칸(특성·카드·모드·정원·속성/공격방식 배율·글)은 `server/app/patch_sections.json`(`GET /admin/patch_sections`, `python3 tools/patch_keys.py`로 다시 만듦, check 포함) |
| `rules` 게임 코드 수치 (2026-11-03, `Rules.CODE`) | 같은 `rules.all`/`rules."N"` 안에 `"<이름>.<변수>"` 또는 `"<이름>.<변수>.<칸>"`. 이름: Tower·Projectile·Orb·Main·Modes·RxMore·Pat·MapRule·Skill, 변수는 그 스크립트의 대문자 `static var`(숫자·숫자 배열·숫자 사전). 예) `"Tower.HIT.laser": 4.0`(레이저 기본 피해), `"Tower.BASE_IV.shot": 0.4`(직선탄 간격), `"Tower.SHAPE.spray_ang": 0.45`(분사 반각), `"Projectile.PROJ.iron_spd": 260`, `"Orb.KIND.boss_hp": 10`, `"Main.CORE_MAX_HP": 12`, `"RxMore.IV.plasma": 2.0`, `"Tower.CHARGE_MUL.0": 6`. 반응별 다시 터지는 간격 배율 `rxiv_<반응 id>`(1). 정수 칸은 정수로, 모르는 이름·칸·숫자 아닌 값은 무시, 패치를 빼면 원래대로. 점수 검증(validate.py)은 맵 체력·회랑 구체 수·물량·성난 보스·구체 종류 체력이 기본값보다 커지면 상한을 넓힘. 예전 게임은 점 있는 키를 무시 |
| `rules_desc."N"` | 시작 화면 규칙 설명 |
| `perks` | 특성 수치: `power` 0.15, `haste` 0.12, `reach` 0.12, `core` 3, `reroll` 1, `luck` 0.2, `regen` 1(처음 고른 회복의 웨이브당 체력), `regen_more` 0.5(겹친 회복 하나당, 소수 가능), `slow` 0.08, `harmony` 0.5·`harmony_cap` 0.2(조화가 올려 주는 공격 속도 상한), `shield` 1·`shield_max` 3·`shield_all` 4(실드), `rampart` 1·`rampart_max` 4·`rampart_push` 140(성벽), `riposte` 0.6(보통 구체 체력 배)·`riposte_more` 0.5·`riposte_r` 160(반격 파동), `overflow` 2(넘친 회복 실드 최대) |
| `perk_desc` | 특성 카드 설명 (수치를 바꾸면 같이 바꾸기) |
| `cards` | 카드 종류 비율(`elem`·`pat`·`mod`·`link`, 합이 1이 아니어도 됨), Lv2 확률 `lv2_base + lv2_wave × 웨이브`(최대 `lv2_max`) |
| `card_enabled` | 카드별 사용 여부. `elem.fire`·`pat.path`·`mod.multi`·`trig.echo`·`link.prism`·`perk.power`처럼 종류와 ID를 붙여 `0`(미사용) 또는 `1`(사용)을 넣는다. 미지정 카드는 사용 상태. 어드민 패치 탭에서 전체 목록을 검색·편집할 수 있다. 새 오브젝트를 만들 수 있도록 속성 카드는 하나 이상 사용 상태로 둔다. 새 패치부터 적용된다. |
| `elem_dmg` | 속성별 피해 배율. 오브젝트에 넣은 속성마다 곱함. 키: fire wood water electric wind ice earth dark light poison metal sound time soul |
| `pat_dmg` | 공격방식별 피해 배율. 키: shot spray thorn stream chain gust shard wall vortex laser lob iron sonic clock wisp |
| `modes` | 모드 점수 배율 (값이 배율 자체, 예 `{"rush": 1.4}`). 키: rush swarm steel glass narrow early angry seal stroll fort three soft ease. 서버 점수 상한도 같은 값을 씀 (`docs/modes.md`) |
| `message` | 시작 화면 공지 |

## 리더보드와 시즌

- 리더보드는 **맵 × 규칙 버전 × 시즌**으로 나뉘고, 계정마다(계정이 없는 예전 기록은 기기마다) 최고 기록 하나만 올라갑니다. 전체·이번 주(7일).
- 모드: 어렵게 모드만 쓴 판은 배율을 곱한 점수로 같은 리더보드에 오릅니다(점수 상한도 배율만큼 올라감). 쉽게 모드를 하나라도 쓴 판은 통계에는 들어가고 리더보드에서는 빠집니다(`hidden`). 모르는 모드·반대 쌍이 든 판은 검증 실패.
- 판도가 바뀌는 패치는 올릴 때 "새 시즌 시작"을 켭니다. 그 패치를 받기 전의 게임으로 한 판은 시즌 0(리더보드 제외, 통계에는 들어감)이 됩니다.
- 새 빌드로 판도가 바뀌면 패치 탭 아래 "새 빌드로 새 시즌 열기"에 그 게임 버전을 적습니다.
- 지난 시즌 기록은 지우지 않습니다 (`/v1/leaderboard?season=N`).
- 예전 정원 모드의 씨앗 나무를 켠 판(모드 목록에 `grow`, 0.5.3~0.7.x 게임)은 받아 두지만 리더보드에는 올리지 않습니다. 정원 모드는 2026-11-04에 없앴고, 패치 JSON의 `garden` 칸은 올릴 때 빠집니다.

## 점수 검증

서버가 게임 공식(`app/validate.py`, main.gd의 웨이브 크기·구체 체력·처치 점수를 옮긴 것)으로 넉넉한 상한을 잡아 넘는 기록은 리더보드에서 뺍니다.
웨이브 대비 점수·처치 수 상한, 웨이브 진행 시간 하한, 기기당 20초·IP당 시간당 60판 제한, 판 기록 HMAC 서명.
HMAC 키는 게임 안에 들어 있어 마음먹은 사람은 뚫을 수 있으니, 수상한 기록은 관리 페이지에서 빼고 기기를 차단합니다.
**게임의 웨이브·점수 공식을 바꾸면 `app/validate.py`도 같이 고칩니다.**

## 수집하는 것 (익명)

게임은 판이 끝날 때 한 번 보냅니다: 기기 무작위 id, 닉네임(선택), 플랫폼, 게임 버전, 패치 번호, 맵, 규칙 버전, 웨이브, 점수, 처치, 최고 콤보, 플레이 시간, 고른 특성, 나온 선택지와 고른 것, 마지막 오브젝트 구성과 피해 몫.
IP는 저장하지 않고 소금 친 해시만 둡니다(빈도 제한용). 게임 설정의 "기록 보내기"를 끄면 아무것도 보내지 않습니다. 오프라인이면 30판까지 모아 뒀다 다음에 보냅니다.
개인정보처리방침은 `app/privacy.md`이고 `https://도메인/privacy`로 보입니다(Google Play·App Store 등록에 쓰는 주소). **보내는 항목을 바꾸면 이 글과 스토어 데이터 보안 신고도 같이 고칩니다.**

### 진행 중 판 (0.5.1 다음 버전부터)
게임은 판마다 판 번호(`run`)를 만들어 이어하기 저장에 넣고, 5·10·15… 웨이브를 막을 때마다 그때까지의 기록을 `ended: false`로, 게임 오버 때 `ended: true`로 보냅니다. 서버는 같은 기기·판 번호면 한 줄을 고치고(선택·구성·피해 출처 표는 갈아 끼움), 웨이브가 오르지 않은 진행 기록이나 끝난 판에 온 기록은 `ignored`로 버립니다. 기기당 간격(`RUN_MIN_INTERVAL`)·IP당 시간 한도(`RUN_PER_IP_HOUR`)는 새 줄에만 걸립니다. 한 번 검증에 걸린 판은 이후 기록이 정상이어도 무효로 남습니다.
진행 중 판도 리더보드에 지금까지 점수로 오르고(`ended: false`, 게임은 "▶ 진행 중" 표시), 관리 페이지 통계의 "끝난 판만"으로 뺄 수 있습니다. `/v1/boot`가 `snap: true`를 줄 때만 게임이 진행 기록을 보내서, 이 서버로 바꾸기 전에는 지금처럼 게임 오버 때만 보냅니다(outbox에는 판마다 최신 기록 하나만 남김).

## 계정과 진행 저장 (0.5.3)

어느 기기(Windows·Mac·iOS·Android)에서든 같은 진행을 이어 가려고 **계정**과 **로그인 수단**을 나눴습니다 (`app/accounts.py`).

- `accounts`: 플레이어. `identities`: 로그인 수단 (`device` = 기기 id + 비밀값 해시, 나중에 `google`·`apple`). (provider, subject)는 계정 하나에만.
- 게임은 처음 켤 때 기기 비밀값(32바이트, `user://account.cfg`)을 만들고 `POST /v1/auth/device`로 **익명 계정**을 받습니다. 그 기기가 예전에 남긴 판 기록은 이때 계정으로 묶입니다. 같은 기기 id에 다른 비밀값이 오면 403(`device_taken`): 저장 파일을 복사해 온 경우라 게임이 새 기기 id를 만듭니다.
- 토큰: `계정.기기.만료.HMAC`, `AUTH_SECRET`(비면 `ADMIN_TOKEN`에서 만듦)으로 서명, `AUTH_TOKEN_DAYS`(30)일. 키를 바꾸면 게임은 401을 받고 기기 인증으로 다시 받습니다.
- 진행(`saves`, `app/progress.py` 형식 1): 맵별 최고 기록·업적·도감·본 안내·처치/판 수(기기별 칸)·선택(맵·규칙·모드·모양·선호 표시·닉네임). 소리·글자 크기 같은 설정은 기기별이라 넣지 않습니다. **덮어쓰지 않고 합칩니다**: 업적·도감 합집합, 최고 기록 키마다 큰 값, 처치·판 수 기기마다 큰 값, 선택은 늦게 고친 쪽. 순서와 상관없이 결과가 같아서 충돌을 묻지 않습니다. 게임(`scripts/progress.gd`)과 서버가 같은 규칙. **클라우드 진행은 리더보드에 쓰지 않습니다** (리더보드는 검증한 판 기록만).
- 진행 중 판(`run_saves`): 쉬는 시간마다 이어하기 저장(run.cfg 글)을 올립니다. 같은 계정의 다른 기기는 시작 화면에 "다른 기기에서 하던 판 이어하기"가 뜨고(같은 게임 버전만, 그 기기에 하던 판이 없을 때), 가져가면(`claim`) 한 판을 그 기기만 이어 합니다. 원래 기기는 다음에 올릴 때 409를 받고 그 판을 지웁니다. 계정당 5판, 30일.
- 소셜 연결(`POST /v1/auth/link`): 처음 보는 소셜이면 지금 계정에 붙이고, 다른 계정에 이미 붙어 있으면 **지금 계정을 그 계정에 합칩니다**(진행 합치기, 판 기록·진행 중 판·로그인 수단을 옮김, 없어진 계정은 `merged_into`). Google·Apple ID 토큰(RS256)은 공개키(JWKS)로 서명·iss·aud·만료를 확인합니다. `GOOGLE_CLIENT_IDS`·`APPLE_CLIENT_IDS`를 비워 두면 501(`provider_not_configured`). 게임 쪽 로그인 화면은 아직 없습니다.
- 차단: 기기를 차단하면 그 기기가 붙은 계정째로.
- `DELETE /v1/account`: 진행·진행 중 판·로그인 수단을 지우고 판 기록은 이름을 지워 리더보드에서 뺀 채 통계로만 남깁니다 (Apple 심사: 로그인을 넣으면 계정 삭제가 필요).
- 마이그레이션: 새 표는 켤 때 만들고, `runs.account_id`는 빈 값 허용 열로 더합니다. 예전 게임(토큰 없음)은 그대로 기기 기록. 예전 서버 이미지로 되돌려도 새 표·열을 안 쓸 뿐이라 다시 올리면 이어집니다. 올리기 전에 아래 백업을 한 번.

### 업적·도감 수집 (0.5.5)
- 진행에 `tally` 칸 `{기기 id: {키: 수}}`: 게임 `scripts/ach.gd`의 누적 수. `pick:<통계 키>`는 카드·특성을 고른 횟수(도감 수집), `rx_kills`·`boss_kills`는 누적, `max:...`는 한 판 최고값. 기기·키마다 큰 값으로 합치고 게임이 보여 줄 때 기기끼리 더합니다(`max:`는 가장 큰 값). 형식 번호는 그대로 1 (칸만 추가: 예전 게임은 `tally`를 안 보내고, 예전 서버는 버림).
- 지난 기록 채우기: `PUT /v1/save` 때 올린 기기의 `past-<기기 id>` 칸이 없으면 그 기기가 0.5.5 전 버전으로 남긴 판 기록(`picks`)으로 카드 고른 횟수를 한 번 채웁니다 (`accounts.past_picks`).
- 칭호: 진행 `lww.title`(업적 id), 판 기록 `title` → `runs.title` 열(켤 때 ALTER로 더함). 닉네임처럼 바꾸면 지난 기록에도. 리더보드 줄마다 `title`.
- `GET /v1/ach_rates`: 업적 보유율 `{players, rates: {id: 0~1}}`. 계정 진행 중 `STATS_MIN_WAVE`(5) 웨이브 이상 기록이 있는 것만 분모, 10분마다 다시 셉니다.

### 소셜 로그인을 붙일 때 남은 일
1. Google Cloud·Apple Developer에서 클라이언트 id를 만들고 `.env`의 `GOOGLE_CLIENT_IDS`·`APPLE_CLIENT_IDS`에 (쉼표로 여러 개: Android·iOS·웹).
2. 게임: 플랫폼마다 로그인 플러그인(Android Credential Manager, iOS Sign in with Apple, Windows·Mac 브라우저 로그인)으로 ID 토큰을 받아 `POST /v1/auth/link {provider, credential}` → 응답의 토큰을 `Account.take`. 설정에 연결·해제·계정 지우기 버튼.
3. iOS에 Google 로그인을 넣으면 Sign in with Apple도 같이 (App Store 4.8).

## 오류 로그

게임(scripts/errlog.gd, Godot 4.5+ `OS.add_logger`)이 엔진 오류·스크립트 오류·경고·printerr을 백트레이스와 같이 모읍니다. 한 번 켤 때 서로 다른 오류 20개까지, 같은 오류는 횟수만 셉니다. 오류마다 그때의 맵·규칙 버전·모드·웨이브·오브젝트 모양을, 보낼 때 게임 버전·패치·플랫폼·OS·기기 id를 붙입니다. `user://logbox.json`에 쌓았다가 30초마다 보내고, "기록 보내기"를 끄면 보내지 않습니다.
관리 페이지 "오류" 탭에서 같은 오류(종류·엔진 위치·스크립트 첫 줄)끼리 묶어 횟수·기기 수·버전을 보고, 줄을 누르면 최근 기록과 백트레이스가 보입니다. 환경 변수 `LOG_PER_DEVICE_HOUR`·`LOG_PER_IP_HOUR`·`LOG_KEEP_DAYS`로 한도·보관 일수를 바꿉니다.

## API

| | |
|---|---|
| `GET /v1/boot?game=&platform=&patch=` | 맞는 패치(서명 포함), 새 버전, 지금 시즌 |
| `POST /v1/runs` | 판 기록 (헤더 `X-Bindu-Mac`: 본문 HMAC-SHA256). `run`·`ended`가 있으면 같은 판을 한 줄로 고침 |
| `GET /v1/leaderboard?map=&rules=&season=&period=all\|week&device=` | 순위 (토큰이 있으면 "나"는 계정 기준) |
| `GET /v1/ach_rates` | 업적 보유율 (0.5.5) |
| `POST /v1/auth/device` | `{device, secret, nick}` → `{token, expires, account, nick, linked, new}` |
| `GET /v1/me` | 계정·붙은 수단 (헤더 `Authorization: Bearer 토큰`, 아래 모두 같음) |
| `GET`·`PUT /v1/save` | 진행 받기 / `{data}` 올리면 서버 것과 합쳐 `{rev, data}` |
| `GET /v1/save/runs`, `PUT`·`DELETE /v1/save/runs/{run}`, `POST /v1/save/runs/{run}/claim` | 진행 중 판 목록·올리기·지우기·가져오기 (다른 기기가 가진 판은 409) |
| `POST /v1/auth/link`, `DELETE /v1/auth/link/{provider}` | 소셜 연결·해제 (`provider`: google·apple) |
| `DELETE /v1/account` | 계정 지우기 |
| `GET /v1/seasons` | 시즌 목록 |
| `POST /v1/logs` | 게임 오류 (헤더 `X-Bindu-Mac`, 한 번에 20개까지, 기기당 시간당 100줄·IP당 300줄, 30일 보관) |
| `GET /privacy` | 개인정보처리방침 (`app/privacy.md`) |
| `/admin/...` | 관리 (헤더 `Authorization: Bearer ADMIN_TOKEN`) |

## 개발

```sh
cd server
pip install -r requirements-dev.txt
pytest -q
```

게임 쪽 점검(서명·HMAC·패치 적용, 서버 없이): 저장소 루트에서 `godot --headless --path . -s tools/online_check.gd`.

계정·진행 맞추기(로컬 서버 + 두 기기): `AUTH_TEST_PROVIDER=1`로 uvicorn을 띄우고, `SERVER_URL`을 그 주소로 바꾼 사본 두 개(config/name이 달라야 user:// 폴더가 다름)에서 `tools/sync_check.gd`를 `a1` → `b` → `a2` 순서로 (창이 있어야 Net이 켜져서 xvfb-run). 자세한 건 스크립트 머리말.

백업: `docker compose exec db pg_dump -U bindu bindu > backup.sql`, 그리고 `server/keys/`.

### macOS 빌드와 릴리스 등록

```sh
./build_macos.command                         # ad-hoc 서명 로컬 QA 빌드
MACOS_SIGN_IDENTITY='Developer ID Application: ...' MACOS_NOTARY_PROFILE=bindu ./build_macos.command
```

Xcode 명령행 도구와 빌드용 libarchive 헤더(`brew install libarchive`)가 필요합니다. 실행 사용자에게는 추가 설치가 필요 없고 macOS의 시스템 libarchive를 사용합니다.
결과는 `build/macos/Bindu.app`, `build/macos/Bindu-macos.zip`. helper와 앱은 Intel·Apple Silicon 공용입니다. 기본 ad-hoc 서명 빌드는 Developer ID 서명·공증한 일반 배포본과 구분하세요. `MACOS_NOTARY_PROFILE`은 미리 설정한 notarytool 키체인 프로필 이름입니다. 개인키·비밀번호를 저장소에 넣지 않습니다.

1. 코드·`application/config/version`을 확정해 빌드하고 실제 업데이트 검사를 마칩니다.
2. 서명·공증 완료 ZIP을 **버전별 변경 불가 URL**로 올립니다.
3. 관리 페이지에서 플랫폼 `macos`, 버전·URL을 등록합니다. 이 서버 변경이 배포되면 ZIP 해시·크기를 자동 계산합니다. 기존 서버에도 `sha256`·`size`를 명시해서 PUT하면 공용 릴리스 서명이 생성됩니다.
4. 구버전 시작 화면에서 [업데이트] → 진행률 → 새 버전 자동 시작을 확인합니다.

설치된 앱에 업데이터가 없는 경우 첫 지원 빌드는 직접 설치해야 합니다. macOS App Store·App Sandbox용 업데이트가 아닙니다. 서버 개인키와 게임에 내장된 공개키는 기존 Windows와 동일한 쌍을 유지합니다.

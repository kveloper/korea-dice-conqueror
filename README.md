# 한반도 주사위 땅따먹기

2026년 정상혁 제작 · 버전 1.1 · Windows x86-64 (Godot 4.7.2) / 모바일·PC 웹

## 웹에서 플레이

[한반도 주사위 땅따먹기 실행](https://kveloper.github.io/korea-dice-conqueror/) · 저장소 `kveloper/korea-dice-conqueror`

- 휴대폰에서는 한 손가락으로 이동하고 두 손가락으로 확대·축소합니다. 가로로 돌리면 조작부가 오른쪽으로 이동합니다. 좁은 화면에서는 상단 막대그래프 아이콘으로 세력과 지방을, 기록 아이콘으로 최근 전투를 확인하세요. 하단의 선택한 시군 이름을 누르면 역사·지리 설명이 열립니다.
- 거점 선택 완료 후 같은 브라우저의 같은 주소에 자동 저장됩니다. Windows 앱, 다른 기기, 다른 주소와는 저장을 공유하지 않습니다. 파일 직접 실행이나 시크릿 모드에서는 브라우저 설정에 따라 저장이 유지되지 않을 수 있습니다.

## 웹판 로컬 빌드 및 실행

저장소 루트에서 실행합니다. 빌드에는 **Python 3.10 이상**의 표준 라이브러리만 필요합니다. 자동 검사는 **Node.js 24**의 내장 모듈을 사용합니다. CI는 Python 3.11과 Node.js 24를 사용하며 별도 패키지 설치가 필요 없습니다.

```sh
node tools/test_web.cjs
python tools/build_web.py
node tools/check_web_build.cjs
python -m http.server 8000 --bind 127.0.0.1 --directory build
```

[로컬 게임 열기](http://127.0.0.1:8000/korea-dice-conqueror/)로 접속합니다. 소스 변경 후 빌드를 다시 실행하고 브라우저를 새로 고치세요. 서버는 Ctrl+C로 종료합니다.

- `tools/test_web.cjs`는 지도 연결, 거점 선택·탈락, 승리 조건 두 가지, 저장 복원과 컴퓨터 대전 8판을 검사합니다.
- `tools/build_web.py`는 `build/korea-dice-conqueror/index.html`과 오프라인용 `build/KoreaDice-Web.zip`을 만듭니다. PC에서는 압축을 풀어 HTML 파일을 직접 열 수도 있습니다.
- `tools/check_web_build.cjs`는 배포 폴더 구성, 템플릿 치환, JavaScript 문법, 지도·지명 데이터와 내장 에셋을 검사합니다.

### 소스와 에셋

| 경로 | 역할 |
| --- | --- |
| `tools/web_src/` | 웹판 HTML 템플릿, CSS, 게임 규칙과 AI, Canvas 지도, 조작 화면을 구현한 JavaScript |
| `project.godot`, `main.tscn`, `*.gd`, `export_presets.cfg` | Windows판 Godot 4.7.2 프로젝트, GDScript 및 Windows 내보내기 설정 |
| `gametable.geojson`, `board.json`, `atlas.json` | 원본 지형, 게임판 데이터, 시군 설명 |
| `font.ttf`, `title.png`, `icon.svg`, `*.wav` | 공용 글꼴, 로고, 아이콘, 효과음 |
| `.sound/*.wav`, `tools/` | 효과음 편집 원본과 제작·검사 도구 |

웹판과 Windows판은 게임 규칙을 각각 구현합니다. 규칙이나 AI를 수정할 때는 `tools/web_src/campaign.js`와 `campaign.gd`를 함께 확인하세요. Godot의 `*.uid`와 `*.import`는 소스와 함께 관리합니다. `build/.gdignore`는 Godot이 빌드 폴더를 스캔하지 않도록 하는 설정입니다. 생성된 HTML, ZIP, 실행 파일, `.godot/` 캐시는 커밋하지 않습니다.

## GitHub Pages 배포

### 처음 전환할 때

1. 첫 소스 커밋을 푸시하기 전에 이 게임 저장소의 [Settings → Pages](https://github.com/kveloper/korea-dice-conqueror/settings/pages)에서 **Build and deployment → Source → GitHub Actions**를 선택합니다. 루트의 기존 배포 파일을 제거하는 커밋이므로 브랜치 게시 설정을 먼저 전환하세요. 별도 추천 워크플로를 만들 필요는 없습니다.
2. Actions가 꺼져 있는 경우 **Settings → Actions → General → Actions permissions**에서 GitHub 제공 액션을 허용하세요. 기존에 환경별 배포 제한을 설정했다면 **Settings → Environments → github-pages**에서 `main` 배포가 허용되는지도 확인하세요.
3. 게임 소스, 에셋, 설정, 워크플로와 기존 루트 배포 파일의 추적 해제를 **한 커밋**에 포함해 `main`에 푸시합니다. **Actions → Deploy web game to Pages**에서 `build`와 `deploy` 결과를 확인하세요.

이후 `main`에 푸시할 때마다 [deploy.yml](.github/workflows/deploy.yml)이 실행됩니다. 수동 배포는 **Actions → Deploy web game to Pages → Run workflow → Branch: main → Run workflow**를 선택합니다. 다른 브랜치에서 수동 실행하면 배포를 건너뜁니다.

GitHub 호스팅 Ubuntu 러너가 게임을 검사하고 빌드한 뒤 검증된 `build/korea-dice-conqueror/`만 `actions/upload-pages-artifact`로 업로드합니다. 별도 배포 작업이 `actions/deploy-pages`로 게시합니다. 빌드에는 `contents: read`, 배포에는 `pages: write`와 `id-token: write`만 부여합니다. 별도 PAT나 `gh-pages` 브랜치는 필요 없습니다.

실행 중인 배포는 완료까지 유지하고 대기 중인 실행은 최신 한 건만 남깁니다. 테스트, 빌드, 결과물 검사 또는 업로드가 실패하면 배포 작업이 시작되지 않아 기존 게시본이 유지됩니다.

### 포털과 iframe

| 게임 이름 | 저장소 이름 | 실행 URL |
| --- | --- | --- |
| 한반도 주사위 땅따먹기 | `korea-dice-conqueror` | [https://kveloper.github.io/korea-dice-conqueror/](https://kveloper.github.io/korea-dice-conqueror/) |

포털은 별도 저장소에서 관리합니다. 독립 페이지 링크와 iframe의 `src`에 같은 URL을 사용합니다.

```html
<iframe title="한반도 주사위 땅따먹기"
        src="https://kveloper.github.io/korea-dice-conqueror/"
        style="width:100%;height:90vh;border:0"></iframe>
```

웹판은 HTML 한 파일에 CSS, JavaScript, 지도 데이터, 이미지, 한글 글꼴과 효과음을 포함합니다. Godot 웹 내보내기나 WASM, 별도 COOP/COEP 헤더가 필요 없습니다. 포털이 스크립트 실행을 제한하면 게임이 작동하지 않을 수 있습니다. 브라우저가 iframe 저장소를 제한하거나 분리하면 자동 저장이 유지되지 않거나 독립 페이지와 공유되지 않을 수 있습니다.

## Windows에서 실행

배포 폴더의 `KoreaDice.exe`를 실행하세요. Godot을 따로 설치할 필요가 없습니다. 소스에서 실행하려면 Godot 4.7.2에서 `project.godot`을 열고 가져오기가 끝난 뒤 F5를 누르세요.

- **게임 시작**에서 다섯 색상별로 **플레이어**, **컴퓨터**, **미참여**를 선택합니다. 최소 두 세력이 참여해야 합니다. 참가 세력을 모두 컴퓨터로 설정하면 관전할 수 있습니다.
- 휠로 확대하고 드래그로 지도를 옮깁니다. **전체**로 초기화합니다. 작은 시군은 확대하거나 이름으로 검색하세요. 지방 이름을 눌러 해당 영역을 강조하고 한 번 더 눌러 해제합니다.
- 시군을 누르면 통치 세력, 병력, 지방, 학습 정보가 표시됩니다. **인접** 목록으로 연결된 시군을 바로 선택할 수 있습니다.
- **Esc**로 게임 메뉴를 열거나 대화창을 닫습니다. 한 개의 자동 저장 슬롯을 사용합니다. 새 게임을 시작하면 이전 기록이 교체됩니다.
- 저장 파일은 Godot의 `user://campaign_v1.save`에 있습니다. Windows 기본 경로는 `%APPDATA%\Godot\app_userdata\한반도 주사위 땅따먹기`입니다.

## 승리와 턴 진행

플레이어가 지도나 검색으로 시작할 시군을 하나씩 고른 뒤 **핵심 거점 확정**을 누릅니다. 컴퓨터 세력은 남은 곳에서 무작위로 한 칸씩 선택합니다. 참가 세력은 각 거점에 병력 3명을 두고 시작하며 나머지 시군은 중립입니다. 레드 → 그린 → 블루 → 옐로우 → 화이트 순으로 진행하며 미참여 세력은 거점 배정과 턴에서 제외됩니다.

**164개 시군을 차지하거나 다른 세력이 모두 탈락해 혼자 남으면 즉시 승리합니다.** 중립지가 남아 있어도 승리할 수 있습니다.

**깃발로 표시된 핵심 거점을 빼앗기면 영토 수와 관계없이 즉시 탈락합니다.** 공격자는 함락한 칸을 얻고, 탈락한 세력의 나머지 영토는 병력 없는 중립지로 돌아갑니다. 왼쪽 세력 현황에서 거점 이름을 누르면 해당 지역을 확대합니다. 이전 버전의 저장 게임은 핵심 거점 없이 이어집니다.

병력이 없는 중립지는 인접한 내 칸에서 1명 이상을 보내면 주사위 없이 점령합니다. 중립지 점령도 공격 1회를 사용합니다.

1. **증원**은 통치 칸 수를 3으로 나눈 몫으로 최소 3명입니다. 온전히 통치한 지방마다 소속 칸 수의 5분의 1을 올림해 더합니다. 지방별 최소 보너스는 2명입니다. 직접 나누어 배치하거나 전선에 자동 배치하세요.
2. **공격**은 턴마다 최대 3회입니다. 한 번은 인접한 적 시군 한 곳과의 전투 전체입니다. 공격지에 최소 1명을 남기고 투입할 병력을 정하세요. 공격 측은 최대 3개, 방어 측은 최대 2개를 굴립니다. 양쪽의 큰 눈부터 짝지어 비교하며 낮은 쪽이 한 명씩 잃습니다. 동점은 방어 측이 이깁니다. 한쪽이 전멸할 때까지 반복하며 공격 측 생존자는 점령한 칸에 남습니다. **상세 보기**에서 마지막 전투의 모든 주사위와 최근 행동을 볼 수 있습니다.
3. **이동**은 한 번만 가능합니다. 내 시군 두 곳이 인접해야 하며 출발지에 한 명 이상 남겨야 합니다. 이동하면 턴이 끝납니다. 공격과 이동은 생략할 수 있습니다.

## 지도와 학습 자료

게임판의 기준은 제공된 `gametable.geojson`의 NAME과 GROUP입니다. 오늘날의 행정구역과 다를 수 있습니다. 원본의 ‘영얌’은 ‘영암’으로 표시합니다. 원래 도형의 접경과 중첩을 이용해 830개 연결을 구한 뒤 해남–제주·진도·완도, 하동–남해, 통영–거제, 울릉–포항·강릉을 양방향으로 추가했습니다. 섬과 해안선은 화면 표시를 위해 단순화했습니다. 지도상의 점선은 추가한 해상 연결입니다.

울릉도 동쪽의 독도는 원본의 동도·서도 윤곽을 보이도록 확대해 표시합니다. 독도를 눌러도 울릉이 선택됩니다. 울릉과 같은 칸이라 별도 병력이나 연결, 점령 수는 없습니다.

시군 설명은 `atlas.json`에서 편집할 수 있습니다. 역사와 지리의 핵심 사례를 짧게 정리했으며 아래 자료를 지명 및 개칭 배경 확인에 참고했습니다.

- 국립국어원 [북한의 언어 정책, 행정 구역과 대학의 이름](https://korean.go.kr/common/download.do?c_file_name=b93a10f7-22aa-494b-8cd8-eb7af079abd5_0.pdf&file_path=reportData&o_file_name=%EB%B6%81%ED%95%9C%EC%9D%98+%EC%96%B8%EC%96%B4%EC%A0%95%EC%B1%85.pdf#page=132)
- 한국민족문화대백과사전 [김형직군](https://encykorea.aks.ac.kr/Article/E0011063), [김정숙군](https://encykorea.aks.ac.kr/Article/E0010397), [풍산군](https://encykorea.aks.ac.kr/Article/E0060384), [성진시](https://encykorea.aks.ac.kr/Article/E0029630), [영광군](https://encykorea.aks.ac.kr/Article/E0037205), [낙원군](https://encykorea.aks.ac.kr/Article/E0011643), [문덕군](https://encykorea.aks.ac.kr/Article/E0019443), [삼지연시](https://encykorea.aks.ac.kr/Article/E0026825)

제공된 title.png와 font.ttf를 사용했습니다. 효과음 세 개는 Sound로 생성한 소리를 편집한 것입니다. 배경음악은 없습니다. Godot 및 구성 라이브러리의 고지는 배포 폴더의 Godot-LICENSE.txt에 있습니다.

## 소스 재생성 및 검사

- 효과음을 다시 추출하려면 NumPy를 설치하고 저장소 루트에서 `python tools/slice_sfx.py`를 실행합니다. 이 명령은 기존 효과음 WAV 세 개를 덮어씁니다.
- 지도 데이터를 바꿀 때 Python과 Shapely 2.1 이상, pyproj로 `python tools/build_board.py`를 실행합니다. 일반 플레이에는 Python이 필요 없습니다.
- 프로젝트 폴더에서 Godot 실행 파일에 `--headless --script tools/test.gd`를 전달하면 인접 관계, 도형, 자동 저장과 컴퓨터 대전을 검사합니다. `-- --smoke`를 전달하면 저장 슬롯을 건드리지 않고 화면 입력 검사를 실행합니다.
- Windows 프리셋은 프로젝트의 `.godot/windows_release_x86_64.exe`를 사용합니다. 다른 PC에서는 [공식 4.7.2 내보내기 템플릿](https://godotengine.org/download/archive/4.7.2-stable/)을 설치한 뒤 사용자 지정 릴리스 템플릿 칸을 비워 기본 템플릿을 사용해도 됩니다.

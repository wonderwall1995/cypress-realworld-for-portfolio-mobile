# 인수인계

## 2026-12-27 Codex — REQ-0006 웹과 모바일 API 및 DB 공유

- 작업·세션: [REQ-0006](tasks/REQ-0006/README.md), [세션](tasks/REQ-0006/sessions/2026-12-27_045038_UTC_codex_4df077c7.md)
- 목표: 웹과 모바일 API 및 DB 공유, fix/e2e-transaction-list-scroll 2fb3d2a
- 진행 상태: 구현 완료. PR #9 기준 브랜치 병합 e95193a. Android 단말에서 업무 흐름 검증이 남았다.
- 결정 사항: 웹 Docker가 단일 API와 DB를 관리한다. 기존 모바일 볼륨 재사용. pnpm 버전 충돌은 웹 폴더에서 Corepack 실행으로 해결.
- 완료한 변경: package.json의 팜 명령을 웹 Docker로 연결하고 backend.compose.yaml 삭제, docs/device-farm.md 갱신.
- 미커밋 파일: 로컬 검사 결과 verification.json만 제외하고 인수인계 기록을 커밋한다.
- 검증 명령·결과: python ../../scripts/harness.py verify . 팜 스케줄러·E2E TypeScript·헤더 검사 통과. 보안 검사 Node 의존성 실패, 의존성 범위 및 Dart 분석 미지원.
- 미검증 항목·제약: 웹 docker:up과 모바일 farm:db:start·farm:api·farm:db:stop 성공. 웹 HTTP 200, checkAuth 401. API와 모바일 E2E에서 DB 이름과 PostgreSQL 시작 시각 일치, 읽기 전용 계정 조회 성공. 컨테이너 종료. Android E2E 미실행.
- 시도했지만 안 된 것: 기존 웹 DB는 미초기화 상태였고 모바일 DB와 포트가 겹쳤다.
- 남은 작업: Android 단말 업무 흐름 확인.
- 다음 시작점: 웹 docker:up 후 모바일 단말 검증.

## 2026-12-24 Claude — REQ-0005 E2E 005·007 해결

- 작업·세션: [REQ-0005](tasks/REQ-0005/README.md), [Claude 세션](tasks/REQ-0005/sessions/2026-12-24_115900_UTC_claude_5ae9669b.md).
- 목표: PR #8 브랜치에서 005·007 E2E 실패를 고친다.
- 작업 폴더·브랜치·기준 커밋: 저장소 루트, `fix/e2e-transaction-list-scroll`, 기준 `feat/loan-auto-transfer`의 `476bd58`, 수정 커밋 `d4d528b`.
- 진행 상태: 완료. [PR #9](https://github.com/wonderwall1995/cypress-realworld-for-portfolio-mobile/pull/9) 열림(base는 PR #8 브랜치), 병합 안 함.
- 결정 사항: 005·007 수정 제외를 [DEC-0001](decisions.md)로 대체. 앱 코드는 바꾸지 않는다.
- 완료한 변경: `scroll-to.ts`의 미는 구역, 005·007의 거래 찾기, 문서.
- 미커밋 파일·사용자 기존 변경: 없음. `docs/ai/verification.json`은 커밋하지 않음.
- 검증 명령·결과: `pnpm farm:test` 000~013 14건 모두 통과(Android 13 에뮬레이터 1대). `pnpm test:types` 통과. harness verify는 실패(회귀·타입·머리말 통과, security failed): webdriverio의 간접 의존성 `parse5` 7.3.0(high 1건)과 `domutils` 3.2.2(high 2건, moderate 4건). 이번에 의존성 파일은 바꾸지 않았다. 고친 판이 메이저 버전(parse5 8.1.1, domutils 4.1.0)이라 별도 작업으로 남긴다. Dart SAST와 pubspec·Gradle은 미지원.
- 미검증 항목·제약: 다른 화면 크기, 실제 휴대폰, 두 단말 병렬, 정식 실행.
- 시도했지만 안 된 것: 없음.
- 남은 작업: PR #8, #9 순서로 병합(사용자 결정). `parse5`·`domutils` 취약점(별도 작업). 011~013의 최종 번호, `farm:api`의 pnpm 버전 문제.
- 다음 시작점: PR #9. 에뮬레이터와 API는 껐고 `rwa-farm-postgres`는 시작 때처럼 켜 두었다.

## 2026-12-24 Claude — REQ-0004 App 대출과 자동이체

- 작업·세션: [REQ-0004](tasks/REQ-0004/README.md), [Claude 세션](tasks/REQ-0004/sessions/2026-12-24_111703_UTC_claude_d4b27e3a.md).
- 목표: 웹 PR #16의 대출과 자동이체를 App에 만들고 PR을 병합 없이 연다.
- 작업 폴더·브랜치·기준 커밋: 저장소 루트, `feat/loan-auto-transfer`, 기준 main `7d104c4`, 기능 커밋 `c6226a3`.
- 진행 상태: 완료. PR [#8](https://github.com/wonderwall1995/cypress-realworld-for-portfolio-mobile/pull/8) 열림, main 병합 안 함.
- 결정 사항: 목록과 등록 화면을 나눈다. 식별자는 웹과 같다. 서버는 웹 [PR #16](https://github.com/wonderwall1995/cypress-realworld-for-portfolio/pull/16)이 있어야 한다. 버전은 0.104로 올렸다.
- 완료한 변경: 화면·통신·위젯 테스트·E2E·문서. 목록은 세션 기록 참조.
- 미커밋 파일·사용자 기존 변경: 기존 사용자 변경 없음. `docs/ai/verification.json`은 커밋하지 않음.
- 검증 명령·결과: flutter test 586 통과, 010~013 E2E 통과, 000~009는 8 통과·2 실패(005·007, 이전과 같은 실패).
- 미검증 항목·제약: 실제 휴대폰, iOS, release 빌드, 배포 서버, 정식 실행, 앱 내 시연.
- 시도했지만 안 된 것: `pnpm farm:api`는 pnpm 버전 차이로 실패. 웹 저장소에서 `pnpm start:api`를 직접 실행한다.
- 남은 작업: 다음 REQ에서 005·007 실패 해결(사용자 결정). 011~013의 최종 번호(사용자), `farm:api`(별도 작업).
- 다음 시작점: 005·007 해결을 위한 새 REQ. 거래 목록에서 `transaction-item-<id>`를 찾지 못하는 원인부터 본다. PR #8. E2E는 `rwa-farm-postgres`와 웹 `feat/loan`의 API를 켠 뒤 `pnpm farm:start`, `pnpm farm:test`.

## 2026-12-17 Codex — REQ-0003 README 불필요한 서술 삭제

- 작업·세션: [REQ-0003](tasks/REQ-0003/README.md), [Codex 세션](tasks/REQ-0003/sessions/2026-12-17_053703_UTC_codex_0847aa1e.md).
- 목표·기준: README 지정 섹션과 본문 삭제 후 커밋·푸시. main `8b33e97f438ae71a817214310e24d2292c72d6fa`, 시작 시 clean. 아래 과거 미커밋 설명은 이전 시점 기록이다.
- 완료 변경: README.md의 문제 프레임, 설계, 아쉬운 점, 회고 (KPT) 삭제와 작업 기록. 제품 코드 변경 없음.
- 검증: git diff --check exit 0, README diff 직접 검토, 전체 프로젝트 README 42개 대상 헤더 잔존 0. security: known_gaps_only; failures=없음; known_gaps=dependency-coverage, dart-sast.
- 미검증: 문서 삭제 작업이므로 verify·빌드·앱 실행·브라우저 렌더링은 재실행하지 않음. 과거 verification은 이번 변경 검증이 아님.
- 실패·제약: 기존 보안 발견·분석 미지원은 별도이며 통과로 보지 않는다. 무관한 코드·이력 변경 없음.
- 현재 상태·다음 시작점: README 커밋 `6d47f4a85c15d6ffb3a467e458da9c9727e1279f` 완료. 기록 커밋 후 함께 origin/main 푸시 진행. 해시·원격 확인은 본 세션 후속 기록과 하네스 REQ-0015에서 확인한다.


## 2026-12-17 Codex — REQ-0002 최종 범위 확정·종료·버전 업

- 작업·세션: [REQ-0002](tasks/REQ-0002/README.md), [같은 Codex 세션](tasks/REQ-0002/sessions/2026-12-17_040750_UTC_codex_0c7a13c5.md). 아래 초기 기록의 API·DB 미검증 상태는 이번 완료 내용으로 대체한다.
- 기준: main `e5903cf4d2b14b16dc32431310713208fabdb4ed`, 시작 clean. 사용자 요청으로 package 0.103.0·앱 실행 기록 VERSION 0.103으로 올리고 커밋·origin/main 푸시한다. 실제 검증한 debug APK는 0.102이며 추가 빌드는 하지 않는다.
- 완료 확인: API·설정·APK 준비, 실제 PostgreSQL 업무 데이터·시험 기록 저장, Android 13 두 단말의 spec 병렬 실행. API 7202는 형제 웹 현재 소스, DB는 전용 Compose rwa-mobile-farm·57232·기존 15개 migration·읽기 전용 E2E 계정. 다른 DB·예전 RWA 볼륨 보존, 비밀값은 Git 제외 파일에만 저장.
- 추가 코드: 단말별 spec·포트·결과 분리, 정식 결과 병합, 동일 APK 버전 확인, offline 프로세스 정리 보완. 자동 회귀 9개·타입·헤더·PowerShell/JS SAST 등 통과 기록이 있고 미해결 팜 차단 문제는 확인되지 않았다. 부재의 보장은 아니다.
- 사용자 확정 범위: 메모리 가용성 추가 시험과 기존 005/007 검증·수정은 종료한다. 두 spec 파일은 변경하지 않았다. 마지막 실행은 로컬 결과 7 passed·2 failed·1 중단이며 전체 통과 아님. 사용자 중단 뒤 번호 2 block API는 200 응답. 번호 1은 DB에서 blocked 확인.
- 현재 종료 상태: 팜 에뮬레이터 2대·이번 RWA API·rwa-farm-postgres 모두 종료 확인. Docker Desktop 및 다른 프로젝트 서비스는 유지, 볼륨·설정·APK·Git 제외 로그 보존.
- 최종 검사: 2026-12-17 05:21:35 UTC 등록 verify에서 회귀 9개 skip 0·타입·헤더·비밀값·Node audit·PowerShell/JS SAST 통과. Dart SAST·pubspec/Gradle 의존성 미지원만 남아 security known_gaps_only exit 3, verify exit 1(전체 통과 아님). diff --check·handoff-check exit 0. 추가 업무 테스트·자원 실험은 재개하지 않는다.
- 커밋: `5111bdc66683adc0d74c5cf73507f124bb772de3`, `feat: add local Android device farm (REQ-0002)`, 기여 Codex. 저장된 REQ·Co-authored-by 확인 완료. 이 결과를 문서 커밋으로 기록한 뒤 함께 origin/main에 푸시한다. 최종 전송 여부는 원격 HEAD와 최종 보고를 기준으로 확인한다.

## 초기 단계 기록 — REQ-0002 Android 팜 구현·실제 동시 세션 확인

- 작업·세션: [REQ-0002](tasks/REQ-0002/README.md), [Codex 세션](tasks/REQ-0002/sessions/2026-12-17_040750_UTC_codex_0c7a13c5.md). 팜 구현 완료, 업무 E2E·DB 저장은 미검증.
- 목표·기준: Android spec 병렬 환경과 PC 자원 제한, 모바일 DB 기록 경로 확인. `main`, `e5903cf4d2b14b16dc32431310713208fabdb4ed`, 시작 작업 트리 clean. 아래 이전 handoff의 기준·미커밋 설명은 과거 시점이다.
- 사용자 결정: Appium 4 유지 + 로컬 단말 풀. Appium 3을 요구하는 Device Farm 플러그인 미도입. Android 13 한 이미지·전용 AVD 2대, 기존 pixel 보존. [지속 결정](decisions.md), [사용법·DB 경로](../device-farm.md).
- 완료 변경: `tests/e2e/farm/`(config·pool·host·CLI·회귀·단말 smoke), `wdio.conf.ts`(UDID·포트·파일 분리), preflight 다중 단말, test-run 정식 병렬 연결·작업별 JSONL 병합, run-code 동일 앱 버전 검사. 기존 step의 중첩 정규식을 파싱으로 바꿔 SAST 발견 해소. package 명령·checks·README·context·decisions·Git ignore·문서 갱신.
- 자동 검사: 최종 `python scripts/harness.py verify projects/cypress-realworld-for-portfolio-mobile`(하네스 루트, 2026-12-17 04:26:06 UTC) — 회귀 8개 skip 0·타입·헤더·비밀값·Node audit·JS/TS SAST 통과. security는 Dart SAST·pubspec/Gradle 의존성 미지원만 남은 `known_gaps_only` exit 3, verify exit 1. 전체 통과 아님. `git diff --check` 통과.
- 실제 동작: SDK API 33 x86_64 이미지 설치, 전용 AVD 2대 생성·부팅·종료 성공. `pnpm farm:smoke` exit 0, 2대 각 1개 통과. 서로 다른 UDID·Appium 세션 ID가 약 30초 중첩. Git 제외 `tests/e2e/logs/farm/`에 plan·smoke·summary 근거. 기본 1536MB·2 vCPU·host GPU·Vulkan 비활성·전체 2대 상한·호스트 RAM 예약 2048MB. 2대 검사 후 가용 약 2.4GB, 업무 서버 포함 최대 대수는 미실측.
- 실패한 방법: 샌드박스 CIM/tsx 권한 제약은 일반 사용자 실행으로 확인. sdkmanager 새 CLI 전환은 도움말로 패키지 식별자 수정. AVD Java toolsdir 누락·ADB CRCRLF 이름 처리 수정. 소프트웨어 GPU는 RAM 사용으로 두 번째 부팅 차단 → host GPU로 2대 성공. 보안 regex 발견은 코드로 해소, 억제 없음.
- 미검증·제약: 업무 API 7202 꺼짐, root/test `.env`·APK 없음. 실제 `farm:test --spec 002 --spec 003` preflight가 이 항목들을 보고 exit 1로 중단. 5432는 다른 프로젝트 PostgreSQL이므로 사용하지 않음. 모바일는 API를 통해 업무 데이터를 변경하고, E2E는 로컬 DB를 읽기만 한다. 결과 저장은 `farm:run`의 번호 서버 경로에 있으나 실제 저장은 이번에 미검증. 실기기·다른 Android 버전·업무 서버 포함 지속 부하 미실측.
- 현재 상태·다음 시작점: 검증용 AVD 2대 종료 완료. 사용자 설정·다른 서비스 미변경, 이 프로젝트 변경 전부 미커밋, 커밋·푸시 없음. API·읽기 전용 DB·번호 서버 설정 준비 후 `farm:start` → 앱 build/install → `farm:test`·`farm:run` 실측. Claude 등 다른 도구의 교차 검토 권장(자동 호출 없음).
- 인수인계 검사: `python scripts/harness.py handoff-check projects/cypress-realworld-for-portfolio-mobile` exit 0. 필드·Git 지문 검사이며 업무 E2E나 미지원 보안 분석의 통과를 뜻하지 않는다.

- 갱신 시각·작성 도구: 2026-12-11, Claude Code
- 목표: 의존성 취약점 해소 — [REQ-0001](tasks/REQ-0001/README.md), 최신 세션 [기록](tasks/REQ-0001/sessions/2026-12-10_161721_UTC_claude_25fdf31d.md)
- 작업 폴더·브랜치·기준 커밋: 저장소 루트, `main`, `011c05f`
- 진행 상태: 완료(커밋 전)
- 결정 사항: 메이저 업그레이드 허용(appium 4, uiautomator2 10), prisma 6 유지 + overrides
- 완료한 변경: `package.json`, `pnpm-workspace.yaml`(overrides), `pnpm-lock.yaml`
- 미커밋 파일·사용자 기존 변경: 위 파일과 `docs/ai/`. 기존 사용자 변경 없음
- 검증 명령·결과: pnpm audit 0건, test:generate·test:types·check-header 통과, appium 4 서버 기동과 드라이버 로드 확인
- 미검증 항목·제약: 실제 e2e(에뮬레이터·웹 Docker·비밀 .env 필요)
- 시도했지만 안 된 것: 없음
- 남은 작업: 다음 e2e 실행 때 appium 4 세션 확인, 프로젝트 맥락(`context.md`) 작성
- 다음 시작점: `git status --short`, 현재 브랜치·커밋 및 diff 확인

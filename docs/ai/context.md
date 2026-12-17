# 프로젝트 맥락

프로젝트 소유자가 채운다. 모르는 항목은 추측하지 않는다.

- 목적: cypress-realworld-for-portfolio의 결제 앱을 Flutter 네이티브 안드로이드로 다시 만든 QA 포트폴리오용 데모 앱(README 기준). 위젯 id는 웹의 data-testid와 같다.
- 주요 경로와 구조: `apps/mobile` Flutter 앱, `tests/e2e` WDIO spec·API·읽기 전용 DB 검증, `tests/e2e/farm` 로컬 Android 단말 풀. 상세: `docs/device-farm.md`.
- 개발 실행 명령: `pnpm build`·`pnpm start`(기존 단일 단말), `pnpm farm:setup`·`pnpm farm:start`·`pnpm farm:install`(팜). `pnpm farm:db:start/stop`은 전용 RWA PostgreSQL, `pnpm farm:api`는 형제 웹 checkout API를 실행한다(7202 실행 중이면 중복 시작하지 않는다). 앱 API 주소는 루트 `.env`, E2E 설정은 `tests/e2e/.env`.
- 검사·테스트 명령: `pnpm farm:check`, `pnpm test:types`, `pnpm farm:smoke`(API·DB 없는 단말 검사), `pnpm farm:test`(업무 spec 분배), `pnpm farm:run`(정식 결과 저장). 자동 검사는 `python ../../scripts/harness.py verify .`.
- 프로젝트 고유 규칙: 미정
- 공유 DB·포트 등 외부 자원: 앱·테스트가 같은 API를 사용해야 한다. 로컬 API 7202, 전용 RWA PostgreSQL 127.0.0.1:57232(Compose rwa-mobile-farm, 기존 볼륨과 분리). E2E는 읽기 전용 DB 사용자로 접속하며 결과는 API를 통해 기록한다. 팜 Appium은 127.0.0.1:4740~4741, emulator 5580~5583, UiAutomator2 8240~8241, MJPEG 7840~7841. 다른 프로젝트의 5432는 사용하지 않는다.

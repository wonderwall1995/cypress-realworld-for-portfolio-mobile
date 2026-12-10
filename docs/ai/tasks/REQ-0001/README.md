# REQ-0001: 의존성 취약점 해소

- 상태: 완료
- 목표: pnpm audit의 moderate 이상 권고가 0건이 되고 e2e 타입 검사와 실행 준비가 통과한다

## 완료 조건

- [x] `pnpm audit --audit-level moderate` 0건(하네스 security의 node-dependencies 통과).
- [x] `pnpm test:generate`, `pnpm test:types`, `check-header` 통과.
- [x] appium 4 서버가 uiautomator2 드라이버를 불러 기동.

## 결정

- 사용자 승인(하네스 REQ-0011 후속): 메이저 업그레이드 허용. appium 3.9.1→4.1.0, appium-uiautomator2-driver 8.7.3→10.7.1.
- prisma는 6 유지(웹 저장소와 같은 버전). prisma 7.10.1도 취약한 effect 3.20.0을 고정해 메이저 업그레이드로 해결되지 않음. 대신 `pnpm-workspace.yaml` overrides로 하위 의존성만 올림: effect ^3.22.1, deepmerge-ts ^8.0.2, readdir-glob ^4.0.0, mocha의 glob ^14.0.6·minimatch ^11.0.8, css-what ^8.1.0. 상위 패키지가 고치면 항목을 지운다.

## 현재 상태·다음 시작점

완료. 커밋·푸시는 하네스 REQ-0011 후속 일괄 작업에서 수행. 전체 e2e(에뮬레이터·웹 Docker 서버·비밀 .env 필요)는 실행하지 않았다. 하네스 security의 Dart·Gradle·JS/TS 분석 not_run은 이번 범위 밖.

## 세션 이력

[sessions/](sessions/)에서 시각·도구별 기록을 확인한다. 최신: [2026-12-10_161721_UTC_claude_25fdf31d.md](sessions/2026-12-10_161721_UTC_claude_25fdf31d.md)

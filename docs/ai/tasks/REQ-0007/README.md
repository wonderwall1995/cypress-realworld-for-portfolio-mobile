# REQ-0007: PR 병합 전 E2E GitHub Actions (Android)

- 상태: 완료
- 목표: main 대상 PR마다 Android 에뮬레이터 E2E가 GitHub Actions에서 실행되어 결과가 PR에 표시된다(병합 차단 없음)

## 완료 조건

- [x] `.github/workflows/e2e.yml` 추가
- [x] PR #11의 GitHub Actions에서 spec 10개 통과

## 결정

- 병합 차단은 설정하지 않는다.
- 서버와 DB는 웹 저장소 `main`을 같은 job에서 띄운다.
- 에뮬레이터는 외부 action 없이 SDK 명령으로 띄운다(Android 13).

## 현재 상태·다음 시작점

[PR #11](https://github.com/wonderwall1995/cypress-realworld-for-portfolio-mobile/pull/11) 통과(run 52365348958). 다음: 병합(사용자).

## 세션 이력

[sessions/](sessions/)에서 시각·도구별 기록을 확인한다.

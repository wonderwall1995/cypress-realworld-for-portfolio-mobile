# REQ-0005: E2E 005·007 거래 목록 실패 해결

- 상태: 완료
- 목표: PR #8 브랜치 기준으로 005·007 E2E가 거래 목록에서 거래를 찾지 못하는 원인을 고치고 통과시킨다

## 완료 조건

- [x] 005·007 실패 원인을 실패 화면과 Appium 로그로 확인
- [x] 005·007 통과
- [x] 공용 `scrollTo` 변경 뒤 000~013 전체 통과

## 결정

- 사용자 결정으로 REQ-0002의 005·007 수정 제외를 대체한다: [DEC-0001](../../decisions.md).
- 앱이 아니라 시험 코드를 고친다. 거래 데이터와 화면은 정상이었다.

## 현재 상태·다음 시작점

수정과 검증 완료. [PR #9](https://github.com/wonderwall1995/cypress-realworld-for-portfolio-mobile/pull/9)가 열려 있다(base는 PR #8의 `feat/loan-auto-transfer`). 병합은 사용자가 정한다.

## 세션 이력

- [Claude 세션](sessions/2026-12-24_115900_UTC_claude_5ae9669b.md)

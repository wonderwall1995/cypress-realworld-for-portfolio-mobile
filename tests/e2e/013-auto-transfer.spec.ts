/**
 * ===== 테스트 코드 공통 머리말 (App) =====
 * 원본은 testcode.template.ts 이다. 모든 *.spec.ts 의 맨 위에 이 글을 똑같이 둔다. 고칠 때는 원본과 모든 사본을 함께 고친다.
 * 웹 저장소의 공통 머리말과 짝이다. [앱]이 붙은 줄은 웹과 다른 줄이다.
 *
 * [세팅]
 * - [앱] 도구: Wdio + Appium (UiAutomator2), TypeScript. 설정은 wdio.conf.ts 에 있다.
 * - 파일 이름: NNN-이름.spec.ts. 웹과 같은 시험은 같은 번호를 쓴다. 번호는 읽는 순서일 뿐, 실행 순서를 약속하지 않는다.
 * - [앱] 제한 시간: 테스트 하나에 8분 (화면이 웹보다 느리다).
 * - [앱] 서버: 테스트 전에 API(Express)와 에뮬레이터가 떠 있고 앱이 깔려 있어야 한다. 앱과 테스트는 같은 서버를 본다.
 * - [앱] 폴더: common/ 은 화면 동작 묶음, common/screen/ 은 화면의 바닥 도구, api/ 는 API 도구, db/ 는 DB를 읽는 도구, fixture/ 는 테스트에 쓰는 값을 만드는 도구다. 만드는 법은 [도구 약속]을 따른다.
 *
 * [의도: 주요 테스트 코드 별 생성 목적]
 * - 테스트 파일 하나는 목적 하나를 가진다. 그 목적을 it() 의 제목에 한 줄로 쓴다. 웹에 짝이 있으면 같은 제목을 쓴다.
 * - 파일은 서로 독립이다. 다른 파일의 결과나 실행 순서에 기대지 않는다. [앱] 에뮬레이터가 하나라서 차례대로 돌린다.
 * - 공통 준비(로그인 등)는 common/ 코드로 한다. 그 기능 자체의 시험은 그 기능의 파일 하나만 맡는다. (예: 회원가입은 000-auth 만 시험한다)
 * - [앱] 웹과 같은 단계 번호를 쓴다. 웹에만 두는 단계는 번호를 비우고 "웹에만" 한 줄을 남긴다.
 *
 * [설계 공통]
 * - [앱] 시작: 앱의 데이터를 비우고 켠다 (웹의 새 브라우저와 같다). goToMain 으로 자기 계정을 준비하고 Main 에서 시작한다.
 * - 판정: 한 동작을 화면과 서버 두 곳에서 본다. 둘 다 맞아야 통과한다.
 * - [앱] 서버 판정: API로 본다. API로 볼 수 없는 것만 DB로 본다 (거절된 돈 요청이 행을 남기지 않았는지, 숨긴 행이 남아 있는지).
 * - [앱] API 시험의 범위: 화면과 짝이 되는 것만 한다. 이 줄이 실패하면 앱을 고쳐야 하는가? 아니면 웹이 맡는다.
 * - [앱] 막음은 두 가지다. 버튼이 꺼지는 곳은 꺼짐을 본다. 눌러야 안내가 나오는 곳은 안내와 함께 서버 값이 그대로인지 본다.
 * - 속도: 소량은 화면으로 한다. 대량(연속 생성, 연속 삭제)은 API로 하고, 화면은 그 결과를 읽을 수 있는지만 본다.
 * - [앱] 개수: 목록에는 화면에 보이는 줄만 있다. 개수는 API로 보고, 화면은 "이 줄이 있다"를 스크롤해서 본다.
 * - 삭제: 앱의 화면 삭제는 숨김(soft delete)이다. 있음/없음은 visible 을 생각해서 본다. 완전 삭제는 API 도구로 한다.
 * - 값: 정식 실행은 서버가 준 번호의 값을, 일부 실행은 무작위 값을 쓴다. 경계값은 따로 정해서 시험한다.
 * - [앱] 새로 읽기: API로 바꾼 것은 화면이 모른다. 당겨서 새로고침하거나 탭을 다시 누른다. 앱을 껐다 켜지 않는다.
 * - [앱] 정리: 사람의 계좌를 지우는 일은 afterEach 에 둔다. 중간에 실패해도 치운다.
 * - 실패: 도구는 자기 동작이 됐는지 스스로 확인하므로, 실패한 줄이 곧 원인 지점이다.
 *
 * [도구 약속] (api/, common/, db/, fixture/ 에 도구를 만들 때 지킨다)
 * - [앱] 받는 것: API와 DB 도구의 첫 번째 인자는 사람(A)이다. A 는 { user, account, api } 이고, A.api 는 화면과 별개인 A의 로그인이다. 화면 도구는 사람이나 값만 받는다.
 * - 판정: 동작 도구(만들기, 지우기, 입금 등)는 그 동작이 됐는지만 확인한다. 그 밖의 판정은 이름이 expect 로 시작하는 도구나 spec 의 expect 줄에 둔다.
 * - 돌려주는 것: 만드는 도구는 만든 것(id 포함)을, 읽는 도구는 읽은 값을 돌려준다. 값이 여럿이면 순서가 아니라 이름 붙은 묶음({ A, B, C })으로 돌려준다.
 * - [앱] 이름: 동사로 시작한다(create, get, delete, expect 등). API 도구는 끝에 WithApi, DB 도구는 끝에 InDb, 화면 판정 도구는 끝에 OnScreen 을 붙인다. 화면 동작 도구는 붙이지 않는다.
 * - [앱] 단계: 도구의 몸체를 step("종류", "도구 이름", ...) 으로 감싼다. 종류는 common, api, fixture 중 하나다. DB 도구는 api 로 적는다. 기록기가 이 단계로 도구별 성공/실패를 모은다.
 * - [앱] 화면 확인: expectScreen 의 대표 식별자는 그 화면에만 있고 스크롤해도 남는 것이다 (웹의 toHaveURL 자리).
 * - [앱] 화면: spec 과 common/ 은 식별자만 쓴다. 찾기, 글자 읽기, 쓰기, 꺼짐 읽기, 스크롤은 common/screen/ 의 도구로만 한다.
 * - [앱] 쓰기: 누르고, 포커스를 기다리고, 쓴다. 포커스 없이 쓰면 화면 구조에는 글자가 보이지만 앱은 받지 못한다(거짓 통과).
 * - [앱] 기다림: 정해진 시간을 기다리지 않는다(pause 금지). 보이기를, 포커스가 오기를, 값이 같아지기를 기다린다.
 * - [앱] 사라짐: not.toBeDisplayed() 를 쓰지 않는다(사라진 요소에서 20초 넘게 헛기다린다). expectHiddenOnScreen 으로 사라지기를 기다린다.
 * - [앱] DB: 읽기만 한다. 내 PC의 DB만 본다. 비밀번호 칸은 스키마에 두지 않는다.
 * - 예외: 값만 만드는 함수(fixture/ 의 random 등)와 common/screen/ 의 바닥 도구는 단계로 감싸지 않는다.
 * ===== 공통 머리말 끝 =====
 */

import { expect } from "@wdio/globals";
import { AutoTransferInput, createAutoTransferWithApi } from "./api/create-auto-transfer";
import { createUsersWithApi } from "./api/create-users";
import { expectProfileBalanceIsAccountSumWithApi } from "./api/expect-profile-balance";
import { getAutoTransfersWithApi } from "./api/get-auto-transfers";
import { getMyBalanceWithApi } from "./api/get-my-balance";
import { getMyLoansWithApi } from "./api/get-my-loans";
import { getMyTransactionsWithApi } from "./api/get-my-transactions";
import { hardDeleteBankAccountsWithApi } from "./api/hard-delete-bank-accounts";
import type { Person } from "./api/person";
import { runAutoTransfersWithApi } from "./api/run-auto-transfers";
import { takeLoanWithApi } from "./api/take-loan";
import { cancelAutoTransfer, confirmAutoTransfer, fillAutoTransfer } from "./common/auto-transfer";
import { expectAutoTransferRunsOnScreen } from "./common/expect-auto-transfer-runs-on-screen";
import { expectProfileBalanceOnScreen } from "./common/expect-profile-balance-on-screen";
import { openApp } from "./common/open-app";
import { leaveToTabs, openFromMore } from "./common/open-from-more";
import { expectTextInsideOnScreen, expectTextOnScreen } from "./common/screen/expect-control";
import { expectScreen } from "./common/screen/expect-screen";
import { byId } from "./common/screen/find";
import { scrollTo } from "./common/screen/scroll-to";
import { tap } from "./common/screen/tap";
import { typeInto } from "./common/screen/type-into";
import { signIn } from "./common/signin";
import { getMoneyRowsInDb } from "./db/get-money-rows";

const LABEL = "auto-transfer";
const START_DOLLARS = 1000; // 두 사람이 처음에 각자 계좌에 가진 돈
const MONTHLY_DOLLARS = 100;

// 하루 전 날짜 (YYYY-MM-DD)
const dayBefore = (day: string) =>
  new Date(Date.parse(`${day}T00:00:00Z`) - 24 * 60 * 60 * 1000).toISOString().slice(0, 10);

// 번호 13은 임시다 (웹과 같다)
describe("13. 자동이체", () => {
  const people: Person[] = [];

  afterEach(async () => {
    for (const who of people.splice(0)) await hardDeleteBankAccountsWithApi(who);
  });

  it("13. 자동이체: 정한 날에 한 번만 보내고, 실패는 이유를 남기며, 해지하거나 대출을 다 갚으면 멈춘다", async () => {
    const { A, B } = await createUsersWithApi(["A", "B"], START_DOLLARS, LABEL);
    people.push(A, B);
    await openApp();
    await signIn(A.user);
    await expectScreen("home");
    const find = async (id: string) => (await getAutoTransfersWithApi(A)).find((auto) => auto.id === id)!;

    // 1) 등록: 0달러는 누르면 안내가 나오고, 비밀번호가 틀리면 등록되지 않는다
    await openFromMore("autoTransfers");
    await fillAutoTransfer(B.user, { amountText: "0", dayOfMonth: 31, memo: "월세" });
    await tap("auto-transfer-submit");
    await expectTextInsideOnScreen("auto-transfer-amount-input", "금액은 1달러 이상이어야 합니다.");
    await typeInto("auto-transfer-amount-input", String(MONTHLY_DOLLARS));
    await tap("auto-transfer-submit");
    await confirmAutoTransfer(`${A.user.password}x`);
    await expectTextInsideOnScreen("auto-transfer-confirm-error", "비밀번호가 맞지 않습니다");
    expect(await getAutoTransfersWithApi(A)).toEqual([]);

    //    맞는 비밀번호로 등록하면 목록에 다음 실행일이 보인다. 등록만으로는 돈이 나가지 않는다
    await confirmAutoTransfer(A.user.password);
    await byId("auto-transfer-new").waitForDisplayed();
    const [monthly] = await getAutoTransfersWithApi(A);
    expect([monthly.amount, monthly.dayOfMonth, monthly.status]).toEqual([MONTHLY_DOLLARS * 100, 31, "active"]);
    await scrollTo(`auto-transfer-status-${monthly.id}`);
    await expectTextOnScreen(`auto-transfer-status-${monthly.id}`, `다음 실행일 ${monthly.nextRunOn}`);
    await expectAutoTransferRunsOnScreen(monthly.id, []);
    expect(await getMyBalanceWithApi(A)).toBe(START_DOLLARS * 100);

    // 2) 실행일: 하루 전에는 실행되지 않고, 그날 한 번 실행되고, 같은 날 다시 확인해도 또 보내지 않는다
    const firstDay = monthly.nextRunOn!;
    expect(await runAutoTransfersWithApi(A, dayBefore(firstDay))).toEqual([]);
    const firstRuns = await runAutoTransfersWithApi(A, firstDay);
    expect(firstRuns.map((run) => [run.dueOn, run.status, run.amount])).toEqual([
      [firstDay, "completed", MONTHLY_DOLLARS * 100],
    ]);
    expect(await runAutoTransfersWithApi(A, firstDay)).toEqual([]);
    let balance = START_DOLLARS - MONTHLY_DOLLARS; // A의 계좌에 있어야 할 금액(달러)

    //    서버 판정: B에게 보낸 거래가 하나 생겼다. 화면 판정: 내 잔액이 줄고, 내역에 완료가 보인다
    const sent = (await getMyTransactionsWithApi(A)).filter((t) => t.senderId === A.user.id);
    expect(sent.map((t) => [t.receiverId, t.amount])).toEqual([[B.user.id, MONTHLY_DOLLARS * 100]]);
    await expectAutoTransferRunsOnScreen(monthly.id, firstRuns);
    await leaveToTabs();
    await expectProfileBalanceOnScreen(balance * 100);

    // 3) 해지: 다음 실행일이 돼도 보내지 않는다
    const secondDay = (await find(monthly.id)).nextRunOn!;
    expect(secondDay > firstDay).toBe(true);
    await openFromMore("autoTransfers");
    await cancelAutoTransfer(monthly.id);
    expect(await runAutoTransfersWithApi(A, secondDay)).toEqual([]);

    // 4) 잔액 부족: 돈도 DB의 행도 그대로이고, 실패가 이유와 함께 남으며, 다음 달에 다시 시도한다
    const base: AutoTransferInput = {
      kind: "transfer",
      fromAccountId: A.account.id,
      receiverId: B.user.id,
      toAccountId: B.account.id,
      amount: 1,
      dayOfMonth: 1,
      password: A.user.password,
    };
    const before = await getMoneyRowsInDb(A);
    const tooMuch = await createAutoTransferWithApi(A, { ...base, amount: START_DOLLARS + 1 });
    expect(tooMuch.status).toBe(201);
    const failDay = (await find(tooMuch.id!)).nextRunOn!;
    const failed = await runAutoTransfersWithApi(A, failDay);
    expect(failed.map((run) => run.status)).toEqual(["failed"]);
    expect(await getMyBalanceWithApi(A)).toBe(balance * 100);
    expect(await getMoneyRowsInDb(A)).toEqual(before);
    const retry = await find(tooMuch.id!);
    expect([retry.status, retry.nextRunOn! > failDay]).toEqual(["active", true]);
    await leaveToTabs();
    await openFromMore("autoTransfers"); // API로 등록한 것을 화면이 다시 읽게 한다
    await expectAutoTransferRunsOnScreen(tooMuch.id!, failed, "선택한 계좌의 잔액이 부족합니다");
    await cancelAutoTransfer(tooMuch.id!);

    // 5) 대출 상환: 1,059달러(이자 59달러 포함)를 매월 500달러씩 갚으면 세 번째에 남은 59달러만 내고 끝난다
    const loan = await takeLoanWithApi(A, {
      product: "credit",
      bankName: "하라은행",
      termMonths: 12,
      bankAccountId: A.account.id,
      amount: 1000,
    });
    balance += 1000 - 1059;
    const repaying = await createAutoTransferWithApi(A, {
      kind: "loan",
      fromAccountId: A.account.id,
      loanId: loan.id,
      amount: 500,
      dayOfMonth: 15,
      password: A.user.password,
    });
    expect(repaying.status).toBe(201);
    const paid: number[] = [];
    for (let month = 1; month <= 3; month += 1) {
      const { nextRunOn } = await find(repaying.id!);
      paid.push(...(await runAutoTransfersWithApi(A, nextRunOn!)).map((run) => run.amount));
    }
    expect(paid).toEqual([50000, 50000, 5900]);
    expect((await getMyLoansWithApi(A))[0].remaining).toBe(0);
    await leaveToTabs();
    await openFromMore("autoTransfers");
    await scrollTo(`auto-transfer-status-${repaying.id}`);
    await expectTextOnScreen(`auto-transfer-status-${repaying.id}`, "상환 완료");
    expect(await expectProfileBalanceIsAccountSumWithApi(A)).toBe(balance * 100);

    // 6) 화면을 거치지 않고 서버에 직접 보내도 거절한다: 틀린 형식 422, 틀린 비밀번호와 남의 계좌 403, 다 갚은 대출 400
    const refused: number[] = [];
    for (const wrong of [
      { amount: 0 },
      { dayOfMonth: 32 },
      { password: `${A.user.password}x` },
      { fromAccountId: B.account.id },
      { kind: "loan" as const, loanId: loan.id },
    ]) {
      refused.push((await createAutoTransferWithApi(A, { ...base, ...wrong })).status);
    }
    expect(refused).toEqual([422, 422, 403, 403, 400]);

    // B는 첫 실행의 금액만 정확히 받았다
    expect(await getMyBalanceWithApi(B)).toBe((START_DOLLARS + MONTHLY_DOLLARS) * 100);
  });
});

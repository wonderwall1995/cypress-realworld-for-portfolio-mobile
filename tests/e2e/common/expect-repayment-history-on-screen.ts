import type { RepaymentInfo } from "../api/get-loan-repayments";
import { step } from "../fixture/step";
import { moneyText } from "./money-text";
import { expectHiddenOnScreen, expectRowCountOnScreen, expectTextInsideOnScreen } from "./screen/expect-control";
import { byId } from "./screen/find";
import { tap } from "./screen/tap";

/**
 * 공통 코드: 대출 화면에서 대출 하나의 상환 내역 창을 열어, 주어진 상환이 빠짐없이 맞게 보이는지 확인하고 닫는다.
 * 금액은 센트로 받는다. 상환이 하나도 없으면 "상환한 내역이 없습니다"가 보여야 한다. 한 화면에 들어오는 짧은 내역에만 쓴다.
 */
export async function expectRepaymentHistoryOnScreen(loanId: string, repayments: RepaymentInfo[]) {
  return step("common", "expectRepaymentHistoryOnScreen", async () => {
    await tap(`loan-history-${loanId}`);
    await byId("loan-history-dialog").waitForDisplayed();
    if (repayments.length === 0) await byId("loan-history-empty").waitForDisplayed();
    await expectRowCountOnScreen("loan-history-item-", repayments.length);
    for (const { id, amount, principal, interest, remainingAfter } of repayments) {
      await expectTextInsideOnScreen(
        `loan-history-item-${id}`,
        `${moneyText(amount)} (원금 ${moneyText(principal)}, 이자 ${moneyText(interest)})`
      );
      await expectTextInsideOnScreen(`loan-history-item-${id}`, `남은 상환액 ${moneyText(remainingAfter)}`);
    }
    await tap("loan-history-close");
    await expectHiddenOnScreen("loan-history-dialog");
  });
}

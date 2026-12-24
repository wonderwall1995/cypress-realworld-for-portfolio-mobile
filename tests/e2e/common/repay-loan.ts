import { step } from "../fixture/step";
import { expectHiddenOnScreen } from "./screen/expect-control";
import { byId } from "./screen/find";
import { tap } from "./screen/tap";
import { typeInto } from "./screen/type-into";

/**
 * 공통 코드: 대출 화면에서 대출 하나의 상환 창을 열고 출금할 계좌를 고른다.
 * 상환 창은 열려 있는 채로 남는다. (금액을 쓰는 것은 부른 쪽의 일이다)
 */
export async function openRepayLoan(loanId: string, accountId: string) {
  return step("common", "openRepayLoan", async () => {
    await tap(`loan-repay-${loanId}`);
    await byId("loan-repay-dialog").waitForDisplayed();
    await tap(`loan-repay-account-${accountId}`);
  });
}

/**
 * 공통 코드: 대출 하나를 갚는다 (금액은 달러, 정수).
 * 서버가 승인해야 창이 닫히므로, 창이 닫히는 것으로 성공을 판정한다.
 */
export async function repayLoan(loanId: string, accountId: string, dollars: number) {
  return step("common", "repayLoan", async () => {
    await openRepayLoan(loanId, accountId);
    await typeInto("loan-repay-amount-input", String(dollars));
    await tap("loan-repay-submit");
    await expectHiddenOnScreen("loan-repay-dialog");
  });
}

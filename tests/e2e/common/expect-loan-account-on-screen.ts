import { step } from "../fixture/step";
import { moneyText } from "./money-text";
import { expectTextInsideOnScreen, expectTextOnScreen } from "./screen/expect-control";
import { scrollTo } from "./screen/scroll-to";

/**
 * 공통 코드: 대출 화면에 대출 계좌의 은행, 계좌 번호, 남은 상환액(센트)이 맞게 보이는지 확인한다.
 * 남은 상환액이 0이면 "상환 완료"가 보여야 한다.
 */
export async function expectLoanAccountOnScreen(
  loan: { id: string; bankName: string; accountNumber: string },
  remainingCents: number
) {
  return step("common", "expectLoanAccountOnScreen", async () => {
    await scrollTo(`loan-remaining-${loan.id}`);
    await expectTextInsideOnScreen(`loan-account-info-${loan.id}`, `${loan.bankName} ${loan.accountNumber}`);
    await expectTextOnScreen(
      `loan-remaining-${loan.id}`,
      remainingCents === 0 ? "상환 완료" : `남은 상환액 ${moneyText(remainingCents)}`
    );
  });
}

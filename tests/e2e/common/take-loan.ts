import { step } from "../fixture/step";
import { byId } from "./screen/find";
import { tap } from "./screen/tap";
import { typeInto } from "./screen/type-into";

/** 대출 화면에서 고르는 것. accountId는 대출금을 받을 내 은행 계좌다 */
export interface LoanChoice {
  product: string;
  bankName: string;
  termMonths: number;
  accountId: string;
}

/**
 * 공통 코드: 대출 화면에서 "대출 받기"를 열고 상품, 대출 은행, 기간, 입금받을 계좌를 고른다.
 * 금액은 쓰지 않는다. (쓰는 것은 부른 쪽의 일이다)
 */
export async function openTakeLoan(choice: LoanChoice) {
  return step("common", "openTakeLoan", async () => {
    await tap("loan-new");
    await tap(`loan-product-${choice.product}`);
    await tap(`loan-bank-${choice.bankName}`);
    await tap(`loan-term-${choice.termMonths}`);
    await tap(`loan-account-${choice.accountId}`);
  });
}

/**
 * 공통 코드: 대출 화면에서 대출을 받는다 (금액은 달러, 정수).
 * 서버가 승인해야 목록으로 돌아가므로, 목록의 "대출 받기" 버튼이 보이는 것으로 성공을 판정한다.
 */
export async function takeLoan(choice: LoanChoice, dollars: number) {
  return step("common", "takeLoan", async () => {
    await openTakeLoan(choice);
    await typeInto("loan-amount-input", String(dollars));
    await tap("loan-submit");
    await byId("loan-new").waitForDisplayed();
  });
}

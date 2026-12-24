import { expect } from "expect-webdriverio";
import { step } from "../fixture/step";
import type { LoanInfo } from "./get-my-loans";
import type { Person } from "./person";

/**
 * API 도구: 이 사람이 대출을 받는다 (POST /api/loans). 금액은 달러, 정수다. 만들어진 대출을 돌려준다.
 * 대출이 되지 않으면(201이 아니면) 이 도구를 부른 줄에서 테스트가 멈춘다.
 */
export async function takeLoanWithApi(
  who: Person,
  input: { product: string; bankName: string; termMonths: number; bankAccountId: string; amount: number }
): Promise<LoanInfo> {
  return step("api", "takeLoanWithApi", async () => {
    const response = await who.api.post("/api/loans", { data: input });
    expect(response.status()).toBe(201);
    return response.json().loan;
  });
}

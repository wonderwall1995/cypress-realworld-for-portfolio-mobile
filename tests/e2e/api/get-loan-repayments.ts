import { expect } from "expect-webdriverio";
import { step } from "../fixture/step";
import type { Person } from "./person";

/** 상환 한 건 (API가 주는 값 중 시험에 쓰는 것). 금액은 모두 센트이고, amount = principal(원금) + interest(이자)다. */
export interface RepaymentInfo {
  id: string;
  amount: number;
  principal: number;
  interest: number;
  remainingAfter: number;
}

/**
 * API 도구: 이 사람의 대출 하나의 상환 내역을 가져온다. 최근에 갚은 것이 먼저다 (GET /api/loans/:id/repayments).
 * 응답이 성공이 아니면 이 도구를 부른 줄에서 테스트가 멈춘다.
 */
export async function getLoanRepaymentsWithApi(who: Person, loanId: string): Promise<RepaymentInfo[]> {
  return step("api", "getLoanRepaymentsWithApi", async () => {
    const response = await who.api.get(`/api/loans/${loanId}/repayments`);
    expect(response.ok()).toBeTruthy();
    return response.json().repayments;
  });
}

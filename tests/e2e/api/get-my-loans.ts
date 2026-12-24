import { expect } from "expect-webdriverio";
import { step } from "../fixture/step";
import type { Person } from "./person";

/** 대출 한 건 (API가 주는 값 중 시험에 쓰는 것). amount(원금), interest(이자), remaining(남은 상환액)은 센트, annualRateBp는 0.01% 단위다. */
export interface LoanInfo {
  id: string;
  bankAccountId: string;
  product: string;
  bankName: string;
  accountNumber: string;
  amount: number;
  termMonths: number;
  interest: number;
  remaining: number;
  annualRateBp: number;
}

/**
 * API 도구: 이 사람이 받은 대출을 모두 가져온다. 최근에 받은 것이 먼저다 (GET /api/loans).
 * 응답이 성공이 아니면 이 도구를 부른 줄에서 테스트가 멈춘다.
 */
export async function getMyLoansWithApi(who: Person): Promise<LoanInfo[]> {
  return step("api", "getMyLoansWithApi", async () => {
    const response = await who.api.get("/api/loans");
    expect(response.ok()).toBeTruthy();
    return response.json().loans;
  });
}

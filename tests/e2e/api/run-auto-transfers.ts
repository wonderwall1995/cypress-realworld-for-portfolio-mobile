import { expect } from "expect-webdriverio";
import { step } from "../fixture/step";
import type { Person } from "./person";

/** 자동이체 실행 한 번 (API가 주는 값 중 시험에 쓰는 것). amount는 센트, reason은 실패한 이유다 */
export interface AutoTransferRunInfo {
  id: string;
  autoTransferId: string;
  dueOn: string;
  amount: number;
  status: "completed" | "failed";
  reason: string | null;
}

/**
 * API 도구: 이 사람의 자동이체를 그 날짜(YYYY-MM-DD)가 된 것처럼 실행하고, 이번에 실행된 것을 돌려준다.
 * 정한 날을 기다릴 수 없어서 시연용 API를 쓴다 (POST /api/demo/autoTransfers/run). 자기 자동이체만 실행된다.
 * 실행할 것이 없으면 빈 목록이다. 응답이 성공이 아니면 이 도구를 부른 줄에서 테스트가 멈춘다.
 */
export async function runAutoTransfersWithApi(who: Person, date: string): Promise<AutoTransferRunInfo[]> {
  return step("api", "runAutoTransfersWithApi", async () => {
    const response = await who.api.post("/api/demo/autoTransfers/run", { data: { date } });
    expect(response.status()).toBe(200);
    return response.json().runs;
  });
}

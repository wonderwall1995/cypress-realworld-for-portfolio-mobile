import { expect } from "expect-webdriverio";
import { step } from "../fixture/step";
import type { Person } from "./person";

/** 자동이체 하나 (API가 주는 값 중 시험에 쓰는 것). amount는 센트, nextRunOn은 YYYY-MM-DD이고 끝났으면 null이다 */
export interface AutoTransferInfo {
  id: string;
  kind: string;
  amount: number;
  dayOfMonth: number;
  status: "active" | "canceled" | "finished";
  nextRunOn: string | null;
}

/**
 * API 도구: 이 사람의 자동이체를 모두 가져온다. 최근에 등록한 것이 먼저다 (GET /api/autoTransfers).
 * 응답이 성공이 아니면 이 도구를 부른 줄에서 테스트가 멈춘다.
 */
export async function getAutoTransfersWithApi(who: Person): Promise<AutoTransferInfo[]> {
  return step("api", "getAutoTransfersWithApi", async () => {
    const response = await who.api.get("/api/autoTransfers");
    expect(response.ok()).toBeTruthy();
    return response.json().autoTransfers;
  });
}

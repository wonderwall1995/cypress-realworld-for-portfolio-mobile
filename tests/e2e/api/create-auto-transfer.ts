import { step } from "../fixture/step";
import type { Person } from "./person";

/** 자동이체 등록 요청. 금액은 달러, 정수다. transfer는 receiverId와 toAccountId를, loan은 loanId를 쓴다 */
export interface AutoTransferInput {
  kind: "transfer" | "loan";
  fromAccountId: string;
  amount: number;
  dayOfMonth: number;
  password: string;
  receiverId?: string;
  toAccountId?: string;
  loanId?: string;
}

/**
 * API 도구: 자동이체 등록을 서버에 직접 보내고, 상태 코드와 만들어진 자동이체의 id를 돌려준다 (POST /api/autoTransfers).
 * 거절을 시험할 때도 쓰므로 성공인지 판정하지 않는다. 판정은 부른 쪽의 expect 줄에 둔다. (성공은 201, 거절이면 id는 undefined)
 */
export async function createAutoTransferWithApi(
  who: Person,
  input: AutoTransferInput
): Promise<{ status: number; id: string | undefined }> {
  return step("api", "createAutoTransferWithApi", async () => {
    const response = await who.api.post("/api/autoTransfers", { data: input });
    const status = response.status();
    return { status, id: status === 201 ? response.json().autoTransfer.id : undefined };
  });
}

import { step } from "../fixture/step";
import { expectTextOnScreen } from "./screen/expect-control";
import { byId } from "./screen/find";
import { scrollTo } from "./screen/scroll-to";
import { tap } from "./screen/tap";
import { typeInto } from "./screen/type-into";

/**
 * 공통 코드: 자동이체 화면에서 "자동이체 등록"을 열고, 다른 회원에게 보내는 자동이체의 받는 사람, 금액(달러), 날, 메모를 채운다.
 * 받는 사람은 아이디로 찾아서 id 로 고른다. 계좌는 처음 골라진 것을 그대로 쓴다.
 * 등록 버튼은 누르지 않는다. (누르는 것은 부른 쪽의 일이다)
 */
export async function fillAutoTransfer(
  receiver: { id: string; username: string },
  input: { amountText: string; dayOfMonth: number; memo: string }
) {
  return step("common", "fillAutoTransfer", async () => {
    await tap("auto-transfer-new");
    await tap("auto-transfer-receiver-change");
    await typeInto("user-list-search-input", receiver.username);
    await tap(`user-list-item-${receiver.id}`);
    await byId("auto-transfer-receiver").waitForDisplayed();
    await typeInto("auto-transfer-amount-input", input.amountText);
    await tap(`auto-transfer-day-${input.dayOfMonth}`);
    await typeInto("auto-transfer-memo-input", input.memo);
  });
}

/**
 * 공통 코드: 확인 창에 비밀번호를 쓰고 "등록"을 누른다. 확인 창이 열려 있을 때 부른다.
 * 누르기까지만 한다: 등록됐는지, 오류 문구가 나왔는지는 부른 쪽이 판정한다.
 */
export async function confirmAutoTransfer(password: string) {
  return step("common", "confirmAutoTransfer", async () => {
    await byId("auto-transfer-confirm-dialog").waitForDisplayed();
    await typeInto("auto-transfer-confirm-password", password);
    await tap("auto-transfer-confirm-confirm");
  });
}

/**
 * 공통 코드: 자동이체 화면에서 자동이체 하나를 해지한다 (앱은 한 번 더 묻는다).
 * 상태가 "해지됨"으로 바뀌는 것으로 성공을 판정한다.
 */
export async function cancelAutoTransfer(autoTransferId: string) {
  return step("common", "cancelAutoTransfer", async () => {
    await tap(`auto-transfer-cancel-${autoTransferId}`);
    await tap("auto-transfer-cancel-confirm");
    await scrollTo(`auto-transfer-status-${autoTransferId}`);
    await expectTextOnScreen(`auto-transfer-status-${autoTransferId}`, "해지됨");
  });
}

import type { AutoTransferRunInfo } from "../api/run-auto-transfers";
import { step } from "../fixture/step";
import { moneyText } from "./money-text";
import { expectHiddenOnScreen, expectRowCountOnScreen, expectTextInsideOnScreen } from "./screen/expect-control";
import { byId } from "./screen/find";
import { tap } from "./screen/tap";

/**
 * 공통 코드: 자동이체 화면에서 자동이체 하나의 실행 내역 창을 열어, 주어진 실행이 빠짐없이 맞게 보이는지 확인하고 닫는다.
 * 실행마다 날짜, 금액, 완료 또는 실패가 보여야 한다. 실패의 이유(화면의 문장)를 주면 그것도 본다. 실행이 없으면 없다는 안내가 보여야 한다.
 */
export async function expectAutoTransferRunsOnScreen(
  autoTransferId: string,
  runs: AutoTransferRunInfo[],
  failureText?: string
) {
  return step("common", "expectAutoTransferRunsOnScreen", async () => {
    await tap(`auto-transfer-runs-${autoTransferId}`);
    await byId("auto-transfer-runs-dialog").waitForDisplayed();
    if (runs.length === 0) await byId("auto-transfer-runs-empty").waitForDisplayed();
    await expectRowCountOnScreen("auto-transfer-run-", runs.length);
    for (const { id, dueOn, amount, status } of runs) {
      await expectTextInsideOnScreen(
        `auto-transfer-run-${id}`,
        `${dueOn} · ${moneyText(amount)} · ${status === "completed" ? "완료" : "실패"}`
      );
      if (status === "failed" && failureText) {
        await expectTextInsideOnScreen(`auto-transfer-run-${id}`, failureText);
      }
    }
    await tap("auto-transfer-runs-close");
    await expectHiddenOnScreen("auto-transfer-runs-dialog");
  });
}

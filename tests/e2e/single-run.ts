// 개별 실행 (pnpm test, 일부 또는 전체)의 기록: 번호 서버에서 id를 받고, 끝나면 알린다. 번호와 값은 받지 않는다.
// TEST_RUN_SECRET 이 없거나 서버가 열어 주지 않으면 아무것도 적지 않고 시험만 돈다.
import { mkdirSync, rmSync } from "node:fs";
import { join } from "node:path";
import { keptOutcomes, post, sendOutcome } from "./fixture/run-results";
import { runCode } from "./run-code";

const HERE = import.meta.dirname;

export const runServer = () => process.env.TEST_RUN_SERVER ?? process.env.E2E_API_URL ?? "http://127.0.0.1:7202";

/** 지금 실행의 서버 자리: "12"(정식), "single/3"(개별), undefined(적지 않음) */
export const runPath = () =>
  process.env.TEST_RUN_NO ?? (process.env.TEST_SINGLE_RUN_ID ? `single/${process.env.TEST_SINGLE_RUN_ID}` : undefined);

let stopped = false;

export const openSingleRun = async () => {
  if (process.env.TEST_RUN_NO || !process.env.TEST_RUN_SECRET) return;
  let code: object = {};
  try {
    code = runCode();
  } catch (error) {
    console.warn(`[test run] 코드와 버전을 읽지 못했습니다: ${error instanceof Error ? error.message : error}`);
  }
  const run = await post(runServer(), "/single", {
    platform: "app",
    device: process.env.TEST_RUN_DEVICE || "rwa-mobile",
    code,
  });
  if (!run) return console.warn("[test run] 이 실행은 적지 않습니다: 서버가 열어 주지 않았습니다.");
  mkdirSync(join(HERE, "logs"), { recursive: true });
  const file = join(HERE, "logs", `single-run-results-${process.pid}.jsonl`);
  rmSync(file, { force: true });
  // 시험을 도는 프로세스가 이어받는다
  process.env.TEST_SINGLE_RUN_ID = String(run.id);
  process.env.TEST_RUN_SERVER = runServer();
  process.env.TEST_RUN_RESULTS_FILE = file;
  for (const signal of ["SIGINT", "SIGTERM"] as const) process.once(signal, () => (stopped = true));
};

/** specs: 돈 시험 파일의 수. 결과가 그보다 적으면 서버가 blocked 로 적는다 */
export const closeSingleRun = async (specs: number) => {
  const id = process.env.TEST_SINGLE_RUN_ID;
  if (!id) return;
  let missing = 0;
  for (const outcome of keptOutcomes(process.env.TEST_RUN_RESULTS_FILE!)) {
    if (!(await sendOutcome(runServer(), `single/${id}`, outcome))) missing += 1;
  }
  const event = stopped || missing > 0 ? "block" : "finish";
  const answer = await post(runServer(), `/single/${id}/${event}`, { platform: "app", planned: specs });
  console.log(`[test run] 개별 실행: ${answer?.result ?? "끝을 알리지 못했습니다"}`);
  delete process.env.TEST_SINGLE_RUN_ID;
};

import { existsSync, mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { browser } from "@wdio/globals";
import { closeDb } from "./tests/e2e/db/client";
import { keepOutcome, outcomeOf, post, sendOutcome, startOf } from "./tests/e2e/fixture/run-results";
import { closeSingleRun, openSingleRun, runPath, runServer } from "./tests/e2e/single-run";
import { StepRecord, takeStepRecords } from "./tests/e2e/fixture/step";
import { settings } from "./tests/e2e/farm/host";
import { positiveInteger } from "./tests/e2e/farm/pool";

const E2E = join(__dirname, "tests", "e2e");

// 커밋하지 않는 값 (E2E_API_URL, E2E_DATABASE_URL). 루트의 .env 는 앱 빌드에 넘기는 값만 두는 곳이라 따로 둔다
if (existsSync(join(E2E, ".env"))) process.loadEnvFile(join(E2E, ".env"));

// 이 PC의 자리. 환경 값이 있으면 그것을 쓴다
process.env.ANDROID_HOME ??= join(process.env.LOCALAPPDATA ?? "", "Android", "Sdk");
process.env.JAVA_HOME ??= "C:/Program Files/Android/Android Studio/jbr";

const PKG = "io.github.wonderwall1995.cypress_realworld_for_personal_portfolio_mobile";
const LOGS = join(E2E, "logs"); // 실패했을 때의 화면. 커밋하지 않는다

const takeSteps = () => {
  const steps = takeStepRecords();
  for (const item of steps) {
    console.log(
      `${"  ".repeat(item.depth)}[${item.kind}] ${item.name} ${item.status} ${item.durationMs}ms`
    );
  }
  return steps;
};

// 정식 실행(test-run.ts)의 기록. 시험이 끝나도 정리(afterEach)의 도구까지 모은 뒤에 보낸다
let startedAt = 0;
let ended: { test: TestInfo; result: TestEnd; steps: StepRecord[] } | undefined;
const farm = process.env.E2E_FARM_SLOT !== undefined;
const slot = farm ? positiveInteger(Number(process.env.E2E_FARM_SLOT) + 1, "farm slot", 8) - 1 : 0;
const pool = settings();
const smoke = process.env.E2E_FARM_SMOKE === "1";
const port = farm ? pool.appiumPort + slot : 4733;
const farmSpecs: unknown = farm ? JSON.parse(process.env.E2E_FARM_SPECS ?? "[]") : undefined;
if (farm && (!Array.isArray(farmSpecs) || !farmSpecs.length || farmSpecs.some((file) => typeof file !== "string" || !/^tests\/e2e\/(?:[0-9]{3}-[\w-]+\.spec\.ts|farm\/smoke\.spec\.ts)$/.test(file)))) {
  throw new Error("팜 spec 목록이 올바르지 않습니다.");
}
interface TestInfo {
  title: string;
  file: string;
}
interface TestEnd {
  passed: boolean;
  error?: { message?: string };
  duration: number;
}

// 파일에 먼저 적고 보낸다. 보내지 못해도 시험은 계속한다 (test-run.ts 가 끝에 한 번 더 보낸다). 보내는 것이 살아 있다는 신호도 된다
const recordEnded = async () => {
  if (!ended) return;
  const { test, result, steps } = ended;
  ended = undefined;
  const run = runPath();
  const { TEST_RUN_RESULTS_FILE } = process.env;
  if (!run || !TEST_RUN_RESULTS_FILE) return; // 적지 않는 실행
  const outcome = outcomeOf(test, { ...result, startedAt, durationMs: result.duration }, steps);
  if (!outcome) return;
  keepOutcome(TEST_RUN_RESULTS_FILE, outcome);
  await sendOutcome(runServer(), run, outcome);
};

export const config = {
  runner: "local",
  specs: farm ? farmSpecs as string[] : ["./tests/e2e/[0-9][0-9][0-9]-*.spec.ts"],
  maxInstances: 1, // 단말마다 1세션. 팜 부모가 서로 다른 spec을 여러 단말에 배정한다.
  logLevel: "warn",
  waitforTimeout: 15_000,
  framework: "mocha",
  mochaOpts: { timeout: 13 * 60_000 },
  reporters: ["spec"],
  services: [["appium", { command: "appium", args: { address: "127.0.0.1", port }, logPath: farm ? join(process.env.E2E_FARM_ARTIFACTS ?? LOGS, `appium-${slot}`) : undefined }]],
  hostname: "127.0.0.1",
  port,
  capabilities: [
    {
      platformName: "Android",
      "appium:automationName": "UiAutomator2",
      "appium:appPackage": smoke ? "com.android.settings" : PKG,
      "appium:appActivity": smoke ? ".Settings" : ".MainActivity",
      ...(process.env.ANDROID_SERIAL ? { "appium:udid": process.env.ANDROID_SERIAL } : {}),
      ...(farm ? { "appium:systemPort": pool.systemPort + slot, "appium:mjpegServerPort": pool.mjpegPort + slot } : {}),
      "appium:noReset": true, // 앱의 데이터는 openApp 도구가 테스트마다 비운다
      "appium:forceAppLaunch": true,
      "appium:disableIdLocatorAutocompletion": true,
      "appium:newCommandTimeout": 120,
    },
  ],

  // 개별 실행의 처음과 끝. 정식 실행은 test-run.ts 가 알린다
  onPrepare: async () => {
    if (!smoke) await openSingleRun();
  },
  onComplete: async (_code: number, _config: unknown, _capabilities: unknown, results: { passed: number; failed: number }) => {
    await closeSingleRun(results.passed + results.failed);
  },

  // "시작됨"을 보낸다. 시험은 기다리지 않는다
  beforeTest: (test: TestInfo) => {
    startedAt = Date.now();
    const run = runPath();
    const start = run && startOf(test, startedAt);
    if (start) void post(runServer(), `/${run}/starts`, start);
  },

  afterTest: async (test: TestInfo, _context: unknown, result: TestEnd) => {
    ended = { test, result, steps: takeSteps() };
    if (result.passed) return;
    mkdirSync(LOGS, { recursive: true });
    const name = join(LOGS, `${Date.now()}-${test.title.slice(0, 20).replace(/[^0-9A-Za-z가-힣]/g, "_")}`);
    await browser.saveScreenshot(`${name}.png`);
    writeFileSync(`${name}.xml`, await browser.getPageSource());
  },

  // 정리(afterEach)에서 부른 도구도 그 시험의 것이다
  afterHook: async () => {
    const steps = takeSteps();
    if (!ended) return;
    ended.steps.push(...steps);
    await recordEnded();
  },

  after: async () => {
    await recordEnded(); // 정리가 없는 시험
    await closeDb();
  },
};

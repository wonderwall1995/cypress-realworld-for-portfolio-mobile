import { spawn, type ChildProcess } from "node:child_process";
import { closeSync, existsSync, mkdirSync, openSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { createServer } from "node:net";
import { join } from "node:path";
import { setTimeout as delay } from "node:timers/promises";
import { ADB, APP, AVD_HOME, EMULATOR, JAVA, LOGS, ROOT, SDK, adb, avdName, avdOf, connectedDevices, installedImage, settings } from "./host";
import { currentResources, parseDevices, positiveInteger, shardSpecs, simultaneousSessions, workerLimit, type SessionInterval } from "./pool";

const [command = "doctor", ...args] = process.argv.slice(2);
const config = settings();
const option = (name: string) => {
  const index = args.indexOf(name);
  if (index < 0) return undefined;
  if (!args[index + 1] || args[index + 1].startsWith("--")) throw new Error(`${name} 값이 없습니다.`);
  return args[index + 1];
};
const api = option("--api") ? positiveInteger(option("--api"), "api", 99) : config.api;
const count = option("--count") ? positiveInteger(option("--count"), "count", config.count) : config.count;
const names = Array.from({ length: count }, (_, n) => avdName(api, n));
const children = new Set<ChildProcess>();
let interrupted = false;
for (const signal of ["SIGINT", "SIGTERM"] as const) process.on(signal, () => {
  interrupted = true;
  for (const child of children) {
    if (process.platform === "win32" && child.pid) spawn("taskkill", ["/PID", String(child.pid), "/T", "/F"], { stdio: "ignore", windowsHide: true });
    else child.kill(signal);
  }
});

const run = (file: string, argv: string[], extra: Parameters<typeof spawn>[2] = {}) => new Promise<number>((resolve) => {
  const child = spawn(file, argv, { cwd: ROOT, stdio: "inherit", windowsHide: true, ...extra });
  child.stdin?.end("no\n");
  children.add(child);
  child.on("error", (error) => { console.error(`프로세스 시작 실패: ${error.message}`); children.delete(child); resolve(1); });
  child.on("close", (code) => { children.delete(child); resolve(code ?? 1); });
});
const node = (...argv: string[]) => run(process.execPath, ["--import", "tsx", ...argv]);
const budget = () => ({ ...config, ...currentResources() });
const freePort = (port: number) => new Promise<void>((resolve, reject) => {
  const server = createServer();
  server.once("error", () => reject(new Error(`포트 ${port}가 이미 사용 중입니다.`)));
  server.listen(port, "127.0.0.1", () => server.close(() => resolve()));
});
const requireReady = (devices: string[]) => {
  const connected = connectedDevices();
  for (const id of devices) {
    if (!connected.includes(id)) throw new Error(`단말 ${id}가 연결·승인되지 않았습니다.`);
    if (adb("-s", id, "shell", "getprop", "sys.boot_completed") !== "1") throw new Error(`단말 ${id}의 부팅이 끝나지 않았습니다.`);
  }
};
const selectedDevices = () => {
  const explicit = option("--devices");
  const devices = explicit ? parseDevices(JSON.stringify(explicit.split(",")))
    : process.env.E2E_FARM_DEVICES ? parseDevices(process.env.E2E_FARM_DEVICES)
    : connectedDevices().filter((id) => names.includes(avdOf(id) ?? ""));
  if (!devices.length) throw new Error("켜진 팜 단말이 없습니다. farm:start 또는 --devices ID1,ID2를 사용하세요.");
  requireReady(devices);
  const resources = budget();
  if (resources.freeMb < config.reserveMb) throw new Error("호스트 여유 메모리가 reserveMb 아래입니다. 실행을 중단합니다.");
  const emulatorCount = devices.filter((id) => id.startsWith("emulator-")).length;
  const limit = workerLimit(resources, emulatorCount, devices.length - emulatorCount);
  if (devices.length > limit) throw new Error(`선택 ${devices.length}대, 현재 자원 한도 ${limit}대입니다. --devices로 대수를 줄이세요.`);
  return devices;
};
const setDevices = (devices: string[]) => {
  process.env.E2E_FARM_DEVICES = JSON.stringify(devices);
  process.env.ANDROID_SERIAL = devices[0];
};

/** ADB가 offline이어도 실행 파일·AVD 이름·포트가 일치하는 관리 프로세스만 종료한다. */
async function stopManaged(name: string, port: number) {
  const serial = `emulator-${port}`;
  try { if (avdOf(serial) === name) adb("-s", serial, "emu", "kill"); } catch { /* offline */ }
  if (process.platform === "win32") {
    const code = await run("powershell.exe", ["-NoProfile", "-NonInteractive", "-File", join(ROOT, "tests/e2e/farm/stop-managed.ps1"), "-SdkPath", SDK, "-AvdName", name, "-ConsolePort", String(port)]);
    if (code !== 0) throw new Error(`${name}: 관리 프로세스 정리 실패`);
  } else if (connectedDevices().includes(serial)) {
    throw new Error(`${name}: 단말이 종료되지 않았습니다.`);
  }
}

async function setup() {
  const image = installedImage(api);
  if (!image) throw new Error(`API ${api} x86_64 이미지가 없습니다. Android Studio SDK Manager에서 이미지 하나를 설치하세요.`);
  const manager = join(SDK, "cmdline-tools/latest/lib/avdmanager-classpath.jar");
  const java = join(JAVA, "bin", process.platform === "win32" ? "java.exe" : "java");
  if (!existsSync(manager)) throw new Error("Android cmdline-tools/latest가 없습니다.");
  for (const name of names) {
    const ini = join(AVD_HOME, `${name}.avd`, "config.ini");
    if (existsSync(join(AVD_HOME, `${name}.ini`))) {
      if (!existsSync(ini)) throw new Error(`${name}: 기존 AVD 경로가 예상과 다릅니다. 기존 파일을 보존합니다.`);
      console.log(`${name}: 기존 AVD 유지`);
      continue;
    }
    const code = await run(java, [`-Dcom.android.sdkmanager.toolsdir=${join(SDK, "cmdline-tools/latest")}`, "-classpath", manager, "com.android.sdklib.tool.AvdManagerCli", "create", "avd", "-n", name, "-k", image.id, "-d", "pixel_2"], { stdio: ["pipe", "inherit", "inherit"] });
    if (code !== 0 || !existsSync(ini)) throw new Error(`${name}: AVD 생성 실패`);
    let text = readFileSync(ini, "utf8");
    for (const [key, value] of Object.entries({ "hw.ramSize": config.memoryMb, "hw.cpu.ncore": config.cores, "disk.dataPartition.size": "4G", "hw.lcd.width": 720, "hw.lcd.height": 1280, "hw.lcd.density": 320 })) {
      const line = `${key}=${value}`;
      const lines = text.split(/\r?\n/);
      const index = lines.findIndex((item) => item.startsWith(`${key}=`));
      if (index < 0) lines.push(line);
      else lines[index] = line;
      text = lines.join("\n");
    }
    writeFileSync(ini, text);
    console.log(`${name}: 생성 완료 (기존 pixel AVD는 보존)`);
  }
}

async function start() {
  const attached = connectedDevices();
  const running = attached.filter((id) => names.includes(avdOf(id) ?? ""));
  const limit = Math.min(count, workerLimit(budget(), running.length));
  if (!limit) throw new Error("새 에뮬레이터를 부팅할 메모리·CPU 여유가 없습니다.");
  console.log(`자원 한도 ${limit}대 / 요청 ${count}대. 에뮬레이터당 ${config.memoryMb}MB·${config.cores} vCPU`);
  mkdirSync(LOGS, { recursive: true });
  const booted: string[] = [];
  try {
    for (let slot = 0; slot < limit; slot += 1) {
      if (interrupted) throw new Error("부팅이 중단됐습니다.");
      const name = names[slot];
      const existing = attached.find((id) => avdOf(id) === name);
      if (existing) { booted.push(existing); continue; }
      if (!existsSync(join(AVD_HOME, `${name}.ini`))) throw new Error(`${name}가 없습니다. farm:setup을 먼저 실행하세요.`);
      if (budget().freeMb < config.reserveMb + config.memoryMb + config.overheadMb) throw new Error("부팅 도중 여유 메모리가 줄어 추가 부팅을 중단했습니다.");
      const port = config.port + slot * 2;
      await freePort(port);
      await freePort(port + 1);
      const log = openSync(join(LOGS, `${name}.log`), "a");
      const child = spawn(EMULATOR, ["-avd", name, "-port", String(port), "-memory", String(config.memoryMb), "-cores", String(config.cores), "-no-window", "-no-audio", "-no-boot-anim", "-no-snapshot", "-gpu", config.gpu, "-feature", "-Vulkan"], { detached: true, stdio: ["ignore", log, log], windowsHide: true });
      closeSync(log);
      let failure: Error | undefined;
      child.on("error", (error) => { failure = error; });
      child.unref();
      const id = `emulator-${port}`;
      const deadline = Date.now() + 180000;
      let ready = false;
      while (Date.now() < deadline && !interrupted) {
        if (failure) throw failure;
        if (child.exitCode !== null) throw new Error(`${name}가 종료됐습니다. tests/e2e/logs/farm 로그를 확인하세요.`);
        try { ready = adb("-s", id, "shell", "getprop", "sys.boot_completed") === "1"; } catch { /* 부팅 중 */ }
        if (ready) break;
        await delay(2000);
      }
      if (!ready) {
        await stopManaged(name, port);
        throw new Error(`${name} 부팅 시간 초과 또는 중단`);
      }
      booted.push(id);
      console.log(`${name}: ${id} 준비됨`);
    }
  } finally {
    if (booted.length) console.log(`켜진 팜: ${booted.join(", ")} (종료: pnpm farm:stop --api ${api})`);
  }
}

async function execute(devices: string[], smoke = false) {
  const filters = args.flatMap((value, index) => value === "--spec" ? [args[index + 1]] : []);
  if (filters.some((value) => !value || value.startsWith("--"))) throw new Error("--spec 값이 없습니다.");
  const specs = smoke ? ["tests/e2e/farm/smoke.spec.ts"]
    : readdirSync(join(ROOT, "tests/e2e")).filter((file) => /^\d{3}-.*\.spec\.ts$/.test(file) && (!filters.length || filters.some((filter) => file.includes(filter))))
      .sort().map((file) => `tests/e2e/${file}`);
  if (!specs.length) throw new Error("선택된 spec이 없습니다.");
  const shards = smoke ? devices.map((udid) => ({ udid, specs })) : shardSpecs(specs, devices);
  for (let i = 0; i < shards.length; i += 1) {
    for (const port of [config.appiumPort + i, config.systemPort + i, config.mjpegPort + i]) await freePort(port);
  }
  const id = `${Date.now()}-${process.pid}`;
  const directory = join(LOGS, id);
  mkdirSync(directory, { recursive: true });
  writeFileSync(join(directory, "plan.json"), JSON.stringify({ mode: smoke ? "infrastructure-smoke" : "spec-shards", startedAt: new Date().toISOString(), shards }, null, 2));
  console.log(`동시 실행 ${shards.length}대: ${smoke ? "단말마다 인프라 검사" : `${specs.length}개 spec을 중복 없이 분배`}`);
  const results = await Promise.all(shards.map(async (shard, index) => {
    console.log(`작업 ${index + 1}: ${shard.udid} → ${shard.specs.join(", ")}`);
    const resultFile = join(directory, `outcomes-${index}.jsonl`);
    const code = await run(process.execPath, [join(ROOT, "node_modules/@wdio/cli/bin/wdio.js"), "run", "wdio.conf.ts"], {
      env: { ...process.env, ANDROID_SERIAL: shard.udid, E2E_FARM_SLOT: String(index), E2E_FARM_SPECS: JSON.stringify(shard.specs), E2E_FARM_SMOKE: smoke ? "1" : "0", E2E_FARM_ARTIFACTS: directory, E2E_FARM_SMOKE_FILE: join(directory, `smoke-${index}.json`), TEST_RUN_RESULTS_FILE: process.env.TEST_RUN_NO ? resultFile : "" },
    });
    return { udid: shard.udid, code, resultFile };
  }));
  // 여러 프로세스가 같은 JSONL에 동시에 쓰지 않는다. 각 프로세스가 닫힌 뒤 부모가 합친다.
  if (process.env.TEST_RUN_RESULTS_FILE) {
    const lines = results.map(({ resultFile }) => existsSync(resultFile) ? readFileSync(resultFile, "utf8") : "").join("");
    writeFileSync(process.env.TEST_RUN_RESULTS_FILE, lines);
  }
  const sessions: SessionInterval[] = smoke ? shards.flatMap((_, index) => {
    const file = join(directory, `smoke-${index}.json`);
    return existsSync(file) ? [JSON.parse(readFileSync(file, "utf8")) as SessionInterval] : [];
  }) : [];
  const parallelVerified = smoke && sessions.length === shards.length && simultaneousSessions(sessions);
  writeFileSync(join(directory, "summary.json"), JSON.stringify({ endedAt: new Date().toISOString(), interrupted, parallelVerified, sessions, results: results.map(({ udid, code }) => ({ udid, code })) }, null, 2));
  if (smoke) console.log(`서로 다른 단말의 실제 세션 시간 중첩: ${parallelVerified ? "확인" : "미확인"}`);
  process.exitCode = interrupted || results.some(({ code }) => code !== 0) || (smoke && shards.length > 1 && !parallelVerified) ? 1 : 0;
}

try {
  switch (command) {
    case "doctor":
    case "plan": {
      const devices = connectedDevices();
      const managed = devices.filter((id) => names.includes(avdOf(id) ?? ""));
      console.log(JSON.stringify({ ...budget(), api, count, imageInstalled: Boolean(installedImage(api)), slots: names.map((name, n) => ({ name, provisioned: existsSync(join(AVD_HOME, `${name}.ini`)), serial: `emulator-${config.port + n * 2}` })), connected: devices, managed, capacity: workerLimit(budget(), managed.length), appium: "4 (local per-device servers; no Device Farm plugin)" }, null, 2));
      break;
    }
    case "setup": await setup(); break;
    case "start": await start(); break;
    case "stop":
      for (let slot = 0; slot < names.length; slot += 1) {
        await stopManaged(names[slot], config.port + slot * 2);
        console.log(`${names[slot]}: 팜 에뮬레이터 정리 완료`);
      }
      break;
    case "install": {
      const devices = selectedDevices();
      const apk = join(ROOT, "apps/mobile/build/app/outputs/flutter-apk/app-debug.apk");
      if (!existsSync(apk)) throw new Error("APK가 없습니다. pnpm build를 먼저 실행하세요.");
      for (const id of devices) adb("-s", id, "install", "-r", apk);
      console.log(`${devices.length}대에 debug 앱 설치 완료`);
      break;
    }
    case "test":
    case "run":
    case "execute":
    case "smoke": {
      const devices = selectedDevices();
      setDevices(devices);
      if (command === "run") {
        if (args.includes("--spec")) throw new Error("정식 실행은 전체 spec만 돌립니다.");
        process.exitCode = await node("tests/e2e/test-run.ts");
      } else {
        if (command === "execute" && !process.env.TEST_RUN_NO) throw new Error("execute는 정식 실행 내부 명령입니다.");
        if (command === "test") {
          if (await node("tests/e2e/check-header.mjs") !== 0 || await node("tests/e2e/preflight.ts") !== 0) throw new Error("E2E 준비 검사 실패");
        }
        await execute(devices, command === "smoke");
      }
      break;
    }
    default: throw new Error("명령: doctor, plan, setup, start, stop, install, test, run, smoke");
  }
} catch (error) {
  console.error(`디바이스 팜: ${error instanceof Error ? error.message : String(error)}`);
  process.exitCode = 1;
}

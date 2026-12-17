import { execFileSync, spawnSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { homedir } from "node:os";
import { join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { parseAvdName, positiveInteger } from "./pool";

export const ROOT = resolve(fileURLToPath(new URL("../../..", import.meta.url)));
export const APP = "io.github.wonderwall1995.cypress_realworld_for_personal_portfolio_mobile";
export const SDK = process.env.ANDROID_HOME ?? process.env.ANDROID_SDK_ROOT ?? join(process.env.LOCALAPPDATA ?? homedir(), "Android", "Sdk");
export const JAVA = process.env.JAVA_HOME ?? "C:/Program Files/Android/Android Studio/jbr";
process.env.ANDROID_HOME = SDK;
process.env.JAVA_HOME = JAVA;
const executable = (name: string) => process.platform === "win32" ? `${name}.exe` : name;
export const ADB = join(SDK, "platform-tools", executable("adb"));
export const EMULATOR = join(SDK, "emulator", executable("emulator"));
export const AVD_HOME = process.env.ANDROID_AVD_HOME ?? join(process.env.ANDROID_USER_HOME ?? join(homedir(), ".android"), "avd");
export const LOGS = join(ROOT, "tests/e2e/logs/farm");

export const settings = () => {
  const raw = JSON.parse(readFileSync(join(ROOT, "tests/e2e/farm/config.json"), "utf8"));
  if (!["host", "software", "auto"].includes(raw.gpu)) throw new Error("gpu는 host, software, auto 중 하나여야 합니다.");
  const config = {
    api: positiveInteger(raw.api, "api", 99),
    count: positiveInteger(raw.count, "count", 8),
    memoryMb: positiveInteger(raw.memoryMb, "memoryMb", 16384),
    cores: positiveInteger(raw.cores, "cores", 8),
    gpu: raw.gpu as string,
    reserveMb: positiveInteger(raw.reserveMb, "reserveMb"),
    overheadMb: positiveInteger(raw.overheadMb, "overheadMb"),
    maxWorkers: positiveInteger(raw.maxWorkers, "maxWorkers", 8),
    port: positiveInteger(raw.port, "port", 5600),
    appiumPort: positiveInteger(raw.appiumPort, "appiumPort", 65000),
    systemPort: positiveInteger(raw.systemPort, "systemPort", 65000),
    mjpegPort: positiveInteger(raw.mjpegPort, "mjpegPort", 65000),
  };
  if (config.port < 5554 || config.port % 2) throw new Error("port는 5554~5600의 짝수여야 합니다.");
  const ports = Array.from({ length: Math.max(config.count, config.maxWorkers) }, (_, n) => [config.port + n * 2, config.port + n * 2 + 1, config.appiumPort + n, config.systemPort + n, config.mjpegPort + n]).flat();
  if (new Set(ports).size !== ports.length) throw new Error("팜 포트 범위가 서로 겹칩니다.");
  return config;
};
export const avdName = (api: number, slot: number) => `rwa-farm-api${api}-${slot + 1}`;
export const adb = (...args: string[]) => execFileSync(ADB, args, { encoding: "utf8", timeout: 20000, windowsHide: true, stdio: ["ignore", "pipe", "pipe"] }).trim();
export const connectedDevices = () => adb("devices").split(/\r?\n/).flatMap((line) => /^(\S+)\s+device$/.exec(line)?.[1] ?? []);
export const avdOf = (id: string) => {
  if (!id.startsWith("emulator-")) return undefined;
  const run = spawnSync(ADB, ["-s", id, "emu", "avd", "name"], { encoding: "utf8", timeout: 10000, windowsHide: true });
  return run.status === 0 ? parseAvdName(run.stdout) : undefined;
};
export const installedImage = (api: number) => ["google_apis", "google_apis_playstore", "default"]
  .map((tag) => ({ folder: join(SDK, "system-images", `android-${api}`, tag, "x86_64"), id: `system-images;android-${api};${tag};x86_64` }))
  .find((image) => existsSync(join(image.folder, "package.xml")));

import { cpus, freemem } from "node:os";

export interface Budget {
  freeMb: number;
  logicalCpus: number;
  reserveMb: number;
  memoryMb: number;
  overheadMb: number;
  cores: number;
  maxWorkers: number;
}

export const positiveInteger = (value: unknown, name: string, max = 65535): number => {
  const number = Number(value);
  if (!Number.isInteger(number) || number < 1 || number > max) throw new Error(`${name}: 1~${max} 정수가 필요합니다.`);
  return number;
};

/** 이미 실행 중인 에뮬레이터는 메모리를 할당받았으므로 추가 부팅 예산과 구분한다. */
export const workerLimit = (budget: Budget, runningEmulators = 0, physicalDevices = 0) => {
  const perDevice = budget.memoryMb + budget.overheadMb;
  const memory = Math.max(0, Math.floor((budget.freeMb - budget.reserveMb) / perDevice) + runningEmulators);
  const cpu = Math.max(1, Math.floor((budget.logicalCpus - 2) / budget.cores));
  return Math.min(budget.maxWorkers, cpu, memory + physicalDevices);
};

export const currentResources = () => ({
  freeMb: Math.floor(freemem() / 1024 / 1024),
  logicalCpus: cpus().length,
});

/** 한 spec은 한 단말에만 배정한다. 파일 내부의 순서는 Mocha가 유지한다. */
export const shardSpecs = (specs: string[], devices: string[]) => {
  if (!devices.length) throw new Error("실행할 단말이 없습니다.");
  if (new Set(devices).size !== devices.length) throw new Error("단말 ID가 중복됐습니다.");
  if (new Set(specs).size !== specs.length) throw new Error("spec이 중복됐습니다.");
  return devices.map((udid, index) => ({ udid, specs: specs.filter((_, n) => n % devices.length === index) }))
    .filter((shard) => shard.specs.length > 0);
};

export const parseDevices = (text: string) => {
  const devices: unknown = JSON.parse(text);
  if (!Array.isArray(devices) || devices.length === 0 || devices.some((id) => typeof id !== "string" || !/^[\w.:-]+$/.test(id))) {
    throw new Error("단말 ID 목록이 올바르지 않습니다.");
  }
  if (new Set(devices).size !== devices.length) throw new Error("단말 ID가 중복됐습니다.");
  return devices as string[];
};

export const parseAvdName = (text: string) => text.trim().split(/[\r\n]+/)[0].trim();

export interface SessionInterval { udid: string; sessionId: string; start: number; end: number }
export const simultaneousSessions = (sessions: SessionInterval[]) => sessions.length >= 2
  && new Set(sessions.map((session) => session.udid)).size === sessions.length
  && new Set(sessions.map((session) => session.sessionId)).size === sessions.length
  && Math.max(...sessions.map((session) => session.start)) < Math.min(...sessions.map((session) => session.end));

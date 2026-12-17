import assert from "node:assert/strict";
import { test } from "node:test";
import { parseAvdName, parseDevices, positiveInteger, shardSpecs, simultaneousSessions, workerLimit } from "./pool";
import { stackFile } from "../fixture/step";

const budget = { freeMb: 7360, logicalCpus: 12, reserveMb: 2048, memoryMb: 2048, overheadMb: 512, cores: 2, maxWorkers: 2 };
test("메모리·CPU·설정 상한 중 가장 작은 값으로 제한한다", () => {
  assert.equal(workerLimit(budget), 2);
  assert.equal(workerLimit({ ...budget, freeMb: 4600 }), 0);
  assert.equal(workerLimit({ ...budget, freeMb: 4700 }), 1);
  assert.equal(workerLimit({ ...budget, logicalCpus: 4 }), 1);
  assert.equal(workerLimit({ ...budget, maxWorkers: 1 }), 1);
});
test("부팅된 에뮬레이터의 메모리를 이중으로 차감하지 않는다", () => {
  assert.equal(workerLimit({ ...budget, freeMb: 2300 }, 2), 2);
  assert.equal(workerLimit({ ...budget, freeMb: 2300 }, 0, 2), 2);
});
test("실측한 software 업무 부하 예산으로 2대의 시작 한도를 제한한다", () => {
  const measured = { ...budget, memoryMb: 1536, overheadMb: 3072 };
  assert.equal(workerLimit({ ...measured, freeMb: 10240 }), 1);
  assert.equal(workerLimit({ ...measured, freeMb: 11264 }), 2);
});
test("spec 10개를 두 단말에 중복·누락 없이 분배한다", () => {
  const specs = Array.from({ length: 10 }, (_, n) => `${n}.spec.ts`);
  const shards = shardSpecs(specs, ["emulator-5580", "emulator-5582"]);
  assert.deepEqual(shards.map((shard) => shard.specs.length), [5, 5]);
  assert.deepEqual(shards.flatMap((shard) => shard.specs).sort(), specs.sort());
  assert.equal(new Set(shards.flatMap((shard) => shard.specs)).size, 10);
});
test("일부 spec만 실행하면 빈 작업을 시작하지 않는다", () => {
  assert.equal(shardSpecs(["003-transfer.spec.ts"], ["one", "two"]).length, 1);
});
test("중복 단말·중복 spec·잘못된 값은 조용히 보정하지 않는다", () => {
  assert.throws(() => shardSpecs(["a"], ["same", "same"]));
  assert.throws(() => shardSpecs(["a", "a"], ["one"]));
  assert.throws(() => shardSpecs(["a"], []));
  assert.throws(() => parseDevices('["one","one"]'));
  assert.throws(() => parseDevices('["one;evil"]'));
  assert.throws(() => positiveInteger("NaN", "count"));
  assert.throws(() => positiveInteger(0, "count"));
  assert.deepEqual(parseDevices('["emulator-5580","192.0.2.1:5555"]'), ["emulator-5580", "192.0.2.1:5555"]);
});
test("Windows ADB 콘솔의 CRCRLF에서도 AVD 이름을 식별한다", () => {
  assert.equal(parseAvdName("rwa-farm-api33-1\r\r\nOK\r\r\n"), "rwa-farm-api33-1");
});
test("다른 단말·다른 세션의 시간 중첩만 병렬 실행의 증거로 인정한다", () => {
  const one = { udid: "one", sessionId: "a", start: 10, end: 30 };
  const two = { udid: "two", sessionId: "b", start: 20, end: 40 };
  assert.equal(simultaneousSessions([one, two]), true);
  assert.equal(simultaneousSessions([one, { ...two, start: 31 }]), false);
  assert.equal(simultaneousSessions([one, { ...two, udid: "one" }]), false);
  assert.equal(simultaneousSessions([one, { ...two, sessionId: "a" }]), false);
  assert.equal(simultaneousSessions([one]), false);
});
test("병렬 결과의 단계 출처를 Windows·POSIX 스택에서 읽는다", () => {
  assert.equal(stackFile("    at step (C:\\project\\tests\\e2e\\api\\login.ts:12:3)"), "login.ts");
  assert.equal(stackFile("    at file:///project/login.ts?cache=abc:12:3"), "login.ts");
  assert.equal(stackFile("    at /project/login.ts:12:3"), "login.ts");
  assert.equal(stackFile("    at step (C:\\project name\\get account.ts:12:3)"), "get account.ts");
  assert.equal(stackFile("    at /project/login.ts:bad:3"), undefined);
  assert.equal(stackFile("    at native"), undefined);
});

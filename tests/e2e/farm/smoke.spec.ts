import { browser } from "@wdio/globals";
import assert from "node:assert/strict";
import { writeFileSync } from "node:fs";

describe("팜 인프라", () => {
  it("서로 다른 단말에서 Appium 세션을 동시에 유지한다", async () => {
    const udid = process.env.ANDROID_SERIAL;
    const start = Date.now();
    assert.ok(browser.sessionId);
    assert.equal((browser.capabilities as Record<string, unknown>)["deviceUDID"], udid);
    const window = await browser.getWindowSize();
    assert.ok(window.width > 0 && window.height > 0);
    await browser.pause(30000);
    const result = { infrastructureSmoke: true, udid, sessionId: browser.sessionId, start, end: Date.now() };
    if (process.env.E2E_FARM_SMOKE_FILE) writeFileSync(process.env.E2E_FARM_SMOKE_FILE, JSON.stringify(result));
    console.log(JSON.stringify(result));
  });
});

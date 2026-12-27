import { driver } from "@wdio/globals";
import { step } from "../fixture/step";
import { byId } from "./screen/find";
import { tap } from "./screen/tap";

// 더보기 메뉴로 여는 화면. 만들기 버튼이 그 화면의 대표다 (스크롤해도 남는다)
const PAGES = {
  loans: { menu: "sidenav-loans", mark: "loan-new" },
  autoTransfers: { menu: "sidenav-auto-transfers", mark: "auto-transfer-new" },
} as const;

/** 공통 코드: 더보기 메뉴에서 대출 또는 자동이체 화면을 연다. 탭이 있는 화면에서 부른다. 열 때마다 앱이 목록을 새로 읽는다. */
export async function openFromMore(page: keyof typeof PAGES) {
  return step("common", "openFromMore", async () => {
    await tap("sidenav-more");
    await tap(PAGES[page].menu);
    await byId(PAGES[page].mark).waitForDisplayed();
  });
}

/** 공통 코드: openFromMore 로 연 화면에서 뒤로 나와, 탭이 있는 화면으로 돌아간다. */
export async function leaveToTabs() {
  return step("common", "leaveToTabs", async () => {
    await driver.back();
    await byId("sidenav-more").waitForDisplayed();
  });
}

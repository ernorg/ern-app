import { expect, type Page, test } from "@playwright/test";

test.describe("Frontend", () => {
	let _page: Page;

	test.beforeAll(async ({ browser }, _testInfo) => {
		const context = await browser.newContext();
		_page = await context.newPage();
	});

	test("can go on homepage", async ({ page }) => {
		await page.goto("/");

		await expect(page).toHaveTitle(/Ern CMS/);
		await expect(page.locator("body")).toBeVisible();
	});
});

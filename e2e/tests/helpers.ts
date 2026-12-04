import { expect, Page } from '@playwright/test';

/**
 * Flutter Web desenha em canvas. Para o Playwright enxergar widgets,
 * é preciso ativar a árvore de semântica clicando no botão oculto
 * "Enable accessibility".
 */
export async function openApp(page: Page, route = '/') {
  await page.goto(`/#${route}`);
  await page.waitForSelector('flutter-view', { state: 'attached' });
  const placeholder = page.locator('flt-semantics-placeholder');
  await placeholder.waitFor({ state: 'attached' });
  await placeholder.evaluate((el: HTMLElement) => el.click());
  await page.waitForSelector('flt-semantics');
}

export const text = (page: Page, value: string | RegExp) =>
  page.getByText(value).first();

export async function expectVisibleText(page: Page, value: string | RegExp) {
  await expect(text(page, value)).toBeVisible();
}

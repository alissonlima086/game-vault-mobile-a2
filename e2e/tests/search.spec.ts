import { test, expect } from '@playwright/test';
import { openApp } from './helpers';

test.describe('Pesquisa', () => {
  test('permite digitar no campo de busca', async ({ page }) => {
    await openApp(page, '/search');
    const input = page.getByRole('textbox').first();
    await input.click();
    await page.keyboard.type('zelda');
    await expect(input).toHaveValue(/zelda/i);
  });

  test('exibe sugestões de busca iniciais', async ({ page }) => {
    await openApp(page, '/search');
    for (const name of ['Mario', 'Zelda', 'God of War', 'Minecraft']) {
      await expect(page.getByRole('checkbox', { name })).toBeVisible();
    }
  });

  test('abre o painel de filtros com tipo de conteúdo e lançamento', async ({ page }) => {
    await openApp(page, '/search');
    await page.getByRole('button', { name: 'Filtros' }).click();
    await expect(page.getByText('Filtros de pesquisa').first()).toBeVisible();
    await expect(page.getByText(/Tipo de conteúdo/).first()).toBeVisible();
    await expect(page.getByText(/Lançamento/).first()).toBeVisible();
  });
});

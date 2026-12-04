import { test, expect } from '@playwright/test';
import { openApp } from './helpers';

test.describe('Autenticação', () => {
  test('abre a tela de login', async ({ page }) => {
    await openApp(page, '/login');
    await expect(page.getByText('Entrar').first()).toBeVisible();
  });

  test('ignora redirect externo malicioso no login', async ({ page }) => {
    await openApp(page, '/login?redirect=//evil.com');
    await expect(page.getByText('Entrar').first()).toBeVisible();
    expect(page.url()).not.toContain('evil.com/');
  });
});

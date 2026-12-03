import { test, expect } from '@playwright/test';
import { expectVisibleText, openApp } from './helpers';

test.describe('Navegação principal', () => {
  test('carrega a Home com o título ZVault', async ({ page }) => {
    await openApp(page, '/');
    await expectVisibleText(page, 'ZVault');
  });

  test('abre a tela de Pesquisa pela rota /search', async ({ page }) => {
    await openApp(page, '/search');
    await expectVisibleText(page, 'Pesquisar');
    await expect(page.getByRole('textbox').first()).toBeVisible();
  });

  test('abre a Biblioteca pela rota /library', async ({ page }) => {
    await openApp(page, '/library');
    // Sem sessão, a biblioteca exige login ou mostra o título.
    await expect(
      page.getByText(/Minha Biblioteca|Login necessário|Entrar/).first(),
    ).toBeVisible();
  });
});

test.describe('Perfil no celular: fica na toolbar', () => {
  test.use({ viewport: { width: 390, height: 844 } });

  for (const route of ['/', '/search', '/library']) {
    test(`mostra o ícone de perfil na toolbar em ${route}`, async ({ page }) => {
      await openApp(page, route);
      await expect(page.getByRole('button', { name: 'Perfil' })).toBeVisible();
    });
  }

  test('o ícone de perfil leva ao login quando não há sessão', async ({ page }) => {
    await openApp(page, '/');
    await page.getByRole('button', { name: 'Perfil' }).click();
    await expect(page.getByRole('heading', { name: 'Entrar' })).toBeVisible();
    expect(page.url()).toContain('/login');
  });
});

test.describe('Perfil no desktop: fica só na barra lateral', () => {
  test.use({ viewport: { width: 1440, height: 900 } });

  test('a toolbar não repete o perfil da barra lateral', async ({ page }) => {
    await openApp(page, '/');
    await expect(page.getByRole('button', { name: 'Já tenho conta' })).toBeVisible();
    await expect(page.getByRole('button', { name: 'Perfil' })).toHaveCount(0);
  });
});

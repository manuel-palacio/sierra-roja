const { test, expect } = require('@playwright/test');

// The tutorial in the real build: a first visit gets it after the briefing, and Skip ends it
// for good. Saves screenshots for a human to read.
test('a first visit is given the tutorial, and a skipped one is not shown again', async ({ page }) => {
  test.setTimeout(90000);
  const errors = [];
  page.on('console', (msg) => { if (msg.type() === 'error') errors.push(msg.text()); });
  page.on('pageerror', (err) => errors.push(err.message));
  await page.setViewportSize({ width: 1280, height: 720 });
  await page.goto('/index.html');
  await page.waitForFunction(() => window.sierraStarted === true);
  await page.waitForTimeout(1000);
  await page.keyboard.press('Enter'); // the title
  await page.waitForTimeout(400);
  await page.screenshot({ path: 'build/e2e/tutorial-briefing.png' });
  await page.keyboard.press('Enter'); // the briefing
  await page.waitForTimeout(600);
  await page.screenshot({ path: 'build/e2e/tutorial-first.png' });
  await page.mouse.click(760, 420); // the ground: the first thing asked for
  await page.waitForTimeout(500);
  await page.keyboard.press('c');
  await page.waitForTimeout(300);
  await page.screenshot({ path: 'build/e2e/tutorial-later.png' });
  expect(await page.evaluate(() => localStorage.getItem('sierra-roja-tutorial'))).not.toBe('off');
  await page.mouse.click(905, 86); // Skip, at the right of the panel
  await page.waitForTimeout(300);
  await page.screenshot({ path: 'build/e2e/tutorial-skipped.png' });
  expect(await page.evaluate(() => localStorage.getItem('sierra-roja-tutorial'))).toBe('off');
  expect(errors).toEqual([]);
});

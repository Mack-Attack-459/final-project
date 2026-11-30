const { chromium } = require(process.env.PLAYWRIGHT_MODULE || 'playwright');
const assert = require('node:assert/strict');
assert.equal(process.env.CAE_TEST_DISPOSABLE, '1');
const base = process.env.CAE_TEST_URL || 'http://127.0.0.1:8000';
(async () => {
  const browser = await chromium.launch({ executablePath: process.env.CHROME_PATH });
  const context = await browser.newContext();
  const created = await context.request.post(base + '/api/auth.php', { data: { action: 'signup', firstName: 'Photo', lastName: 'Check', email: `photo${Date.now()}@example.edu`, password: 'photo-password-01!', role: 'Customer' } });
  assert(created.ok());
  const page = await context.newPage();
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(base + '/account.html', { waitUntil: 'networkidle' });
  const field = page.getByLabel('Profile picture URL (optional)', { exact: true });
  const save = page.getByRole('button', { name: 'Save details', exact: true });
  const photo = base + '/assets/hero.png';
  await field.fill(photo);
  await page.locator('.account-photo-preview img').waitFor();
  let requests = 0;
  await page.route('**/api/profile.php', async route => {
    if (route.request().method() === 'POST') {
      requests++;
      await new Promise(resolve => setTimeout(resolve, 250));
    }
    await route.continue();
  });
  await save.click();
  assert(await save.isDisabled());
  await page.locator('[data-form="contact"]').evaluate(form => form.requestSubmit());
  await page.getByRole('status').filter({ hasText: 'contact details were saved' }).waitFor();
  assert.equal(requests, 1, 'Busy forms must not submit twice.');
  assert(await save.isEnabled());
  await page.reload({ waitUntil: 'networkidle' });
  assert.equal(await field.inputValue(), photo);
  assert.equal(await page.locator('.account-photo-preview img').getAttribute('src'), photo);
  for (const width of [320, 768, 1440]) {
    await page.setViewportSize({ width, height: 1000 });
    assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1));
    if (process.env.CAE_SCREENSHOT_DIR) await page.screenshot({ path: `${process.env.CAE_SCREENSHOT_DIR}/account-photo-${width}.png`, fullPage: true });
  }
  await page.unroute('**/api/profile.php');
  await page.route('**/api/profile.php', route => route.fulfill({ status: 500, contentType: 'application/json', body: '{"error":"Test save failure"}' }));
  await save.click();
  await page.getByRole('status').filter({ hasText: 'Test save failure' }).waitFor();
  assert(await save.isEnabled(), 'Save button must recover after an API error.');
  await page.unroute('**/api/profile.php');
  await field.fill('');
  assert.equal(await page.locator('.account-photo-preview img').count(), 0);
  await save.click();
  await page.getByRole('status').filter({ hasText: 'contact details were saved' }).waitFor();
  await page.reload({ waitUntil: 'networkidle' });
  assert.equal(await field.inputValue(), '');
  assert.equal(await page.locator('.account-photo-preview img').count(), 0);
  assert.deepEqual(errors, []);
  await browser.close();
  console.log('PASS: account photo preview/save/persistence/removal, submit duplicate protection, API error recovery, and responsive account layout.');
})().catch(error => { console.error(error); process.exit(1); });

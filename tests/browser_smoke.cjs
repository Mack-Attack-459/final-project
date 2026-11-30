/* Run against a disposable database after installing Playwright as a dev tool.
   PLAYWRIGHT_MODULE can point at an existing Playwright installation. */
const { chromium } = require(process.env.PLAYWRIGHT_MODULE || 'playwright');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
assert.equal(process.env.CAE_TEST_DISPOSABLE, '1', 'Use a disposable database.');
const base = process.env.CAE_TEST_URL || 'http://127.0.0.1:8000';
const image = fs.readFileSync(path.join(__dirname, '../assets/bloom.png'));
(async () => {
  const browser = await chromium.launch({ executablePath: process.env.CHROME_PATH, headless: true });
  const errors = [];
  async function context() {
    const context = await browser.newContext();
    await context.route('**/*', route => {
      if (!route.request().url().startsWith(base)) return route.fulfill({ contentType: 'image/png', body: image });
      return route.continue();
    });
    context.on('page', page => page.on('pageerror', error => errors.push(error.message)));
    return context;
  }
  const customer = await context();
  const page = await customer.newPage();
  const post = async (context, api, data) => {
    const response = await context.request.post(base + '/api/' + api, { data });
    const body = await response.json();
    assert(response.ok(), JSON.stringify(body));
    return body;
  };
  const key = Date.now();
  const email = `browser${key}@example.edu`;
  await page.goto(base + '/create-account.html', { waitUntil: 'networkidle' });
  await page.locator('[name=firstName]').fill('Browser');
  await page.locator('[name=lastName]').fill('Customer');
  await page.locator('[name=email]').fill(email);
  await page.locator('[name=password]').fill('browser-password-01!');
  await page.locator('[name=role]').selectOption('Customer');
  await page.getByRole('button', { name: 'Create account', exact: true }).click();
  await page.waitForURL('**/account.html');
  await page.getByRole('heading', { name: 'Hello, Browser.' }).waitFor();

  const artist = await context();
  await post(artist, 'auth.php', { action: 'signup', firstName: 'Browser', lastName: 'Artist', email: `artist${key}@example.edu`, password: 'browser-password-01!', role: 'Artist' });
  const artwork = await post(artist, 'artworks.php', { title: `Browser purchase ${key}`, description: 'Browser test artwork.', medium: 'Photography', year: 2026, imageUrl: 'https://example.edu/test.png', price: '42.00', availability: 'Available' });

  console.log('Signup passed.');
  await page.goto(`${base}/collection.html`, { waitUntil: 'networkidle' });
  const items = (await (await customer.request.get(base + '/api/artworks.php')).json()).artworks;
  assert.equal(await page.locator('.art-card').count(), items.length, 'Database must replace prototype samples.');
  await page.locator('.filters label').filter({ hasText: 'Photography' }).click();
  await page.locator('.collection-meta select').selectOption('available');
  const expected = items.filter(item => /photo|photograph|camera/i.test(item.medium) && item.availability === 'Available').length;
  assert.equal(await page.locator('.art-card:visible').count(), expected);
  assert.equal(await page.locator('.count').textContent(), `${expected} ${expected === 1 ? 'artwork' : 'artworks'}`);
  await page.getByRole('link', { name: `Browser purchase ${key}` }).click();
  await page.getByRole('button', { name: 'Buy artwork · $42.00' }).waitFor();
  await page.getByRole('button', { name: 'Buy artwork · $42.00' }).click();
  await page.getByRole('button', { name: 'Cancel', exact: true }).click();
  assert.equal((await (await customer.request.get(`${base}/api/artworks.php?id=${artwork.id}`)).json()).artwork.availability, 'Available');
  await page.getByRole('button', { name: 'Buy artwork · $42.00' }).click();
  await page.getByRole('button', { name: 'Confirm fake purchase' }).click();
  await page.waitForURL('**/account.html*');
  await page.getByRole('status').filter({ hasText: 'No payment was charged.' }).waitFor();
  await page.getByRole('heading', { name: `Browser purchase ${key}` }).waitFor();
  await page.goto(`${base}/artwork.html?id=${artwork.id}`, { waitUntil: 'networkidle' });
  assert.equal(await page.locator('.detail-copy > .eyebrow').textContent(), 'SOLD');
  assert.equal(await page.locator('[data-open-checkout]').count(), 0);

  console.log('Checkout and cancellation passed.');
  const artistPage = await artist.newPage();
  await artistPage.goto(`${base}/edit-profile.html`, { waitUntil: 'networkidle' });
  await artistPage.locator('[name=displayName]').fill(`Browser Artist ${key}`);
  await artistPage.locator('[name=biography]').fill('Saved browser biography.');
  await artistPage.getByRole('button', { name: 'Save profile', exact: true }).click();
  await artistPage.getByRole('status').filter({ hasText: 'Profile saved' }).waitFor();
  await artistPage.getByRole('link', { name: 'Preview artist profile' }).click();
  await artistPage.locator('.artist-profile:visible').getByRole('heading', { name: `Browser Artist ${key}` }).waitFor();
  await artistPage.goto(base + '/account.html', { waitUntil: 'networkidle' });
  await artistPage.getByRole('button', { name: 'Save details' }).click();
  await artistPage.getByRole('status').filter({ hasText: 'contact details were saved' }).waitFor();
  await artistPage.goto(base + '/studio.html', { waitUntil: 'networkidle' });
  assert.equal(await artistPage.locator('.stat strong').nth(2).textContent(), '1');
  assert.equal(await artistPage.locator('.sale:visible').count(), 0);

  console.log('Artist profile and account flow passed.');
  const admin = await context();
  await post(admin, 'auth.php', { action: 'signin', email: 'morgan.james@example.edu', password: 'demo-password-01!' });
  const adminPage = await admin.newPage();
  await adminPage.goto(base + '/admin.html', { waitUntil: 'networkidle' });
  assert(await adminPage.locator('#sale-artwork option').count() > 1);
  for (const size of [{ width: 1440, height: 1000 }, { width: 390, height: 844 }]) {
    for (const [target, pages] of [[page, ['index.html','discover.html','collection.html','artists.html','exhibition.html','artwork.html?id=5','account.html']], [artistPage, ['studio.html','edit-profile.html','register-artwork.html']], [adminPage, ['admin.html']]]) {
      await target.setViewportSize(size);
      for (const file of pages) {
        await target.goto(base + '/' + file, { waitUntil: 'networkidle' });
        const geometry = await target.evaluate(() => ({ width: innerWidth, scroll: document.documentElement.scrollWidth }));
        assert(geometry.scroll <= geometry.width + 1, `Horizontal overflow: ${file} at ${size.width}: ${geometry.scroll}`);
      }
    }
  }
  await page.goto(base + '/artwork.html?id=999999', { waitUntil: 'networkidle' });
  await page.getByRole('heading', { name: 'Artwork unavailable' }).waitFor();
  assert.equal(await page.locator('.checkout').count(), 0);
  const guest = await context();
  const guestPage = await guest.newPage();
  await guestPage.setViewportSize({ width: 390, height: 844 });
  await guestPage.goto(base + '/artwork.html?id=11', { waitUntil: 'networkidle' });
  await guestPage.getByRole('link', { name: 'Sign in to buy' }).click();
  await guestPage.locator('[name=email]').fill('olivia.king@example.edu');
  await guestPage.locator('[name=password]').fill('demo-password-01!');
  await guestPage.getByRole('button', { name: 'Sign in', exact: true }).click();
  await guestPage.waitForURL('**/artwork.html?id=11');
  await guestPage.locator('[data-open-checkout]').click();
  await guestPage.getByRole('dialog').waitFor();
  if (process.env.CAE_TEST_SCREENSHOT) await guestPage.screenshot({ path: process.env.CAE_TEST_SCREENSHOT });
  const dialogGeometry = await guestPage.getByRole('dialog').evaluate(dialog => ({ left: dialog.getBoundingClientRect().left, right: dialog.getBoundingClientRect().right, width: innerWidth }));
  assert(dialogGeometry.left >= 0 && dialogGeometry.right <= dialogGeometry.width);
  await guestPage.getByRole('button', { name: 'Cancel', exact: true }).click();
  await guestPage.goto(base + '/collection.html', { waitUntil: 'networkidle' });
  await guestPage.locator('.filters label').filter({ hasText: 'Painting' }).click();
  await guestPage.locator('.collection-meta select').selectOption('unavailable');
  assert.equal(await guestPage.locator('.count').textContent(), '0 artworks');
  assert(await guestPage.locator('.empty').isVisible());
  assert.deepEqual(errors, []);
  await browser.close();
  console.log('PASS: signup, filters, demo checkout cancel/confirm, sold state, purchase history, artist profile/contact updates, admin loading, sign-in return path, empty filters, and desktop/mobile overflow checks; no JS exceptions.');
})().catch(error => { console.error(error); process.exit(1); });

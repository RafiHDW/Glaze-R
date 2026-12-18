// The default and Janitor layouts are for reading: a header with the avatar,
// the name and one menu button, then the text. The rest is in that menu.
import { test, expect } from '@playwright/test';

async function open(page, layout) {
  await page.setViewportSize({ width: 390, height: 800 });
  await page.goto('/assets/chat_webview/index.html');
  await page.waitForFunction(() => !!window.bridge);
  await page.evaluate((name) => {
    window.__sent = [];
    window.bridge._sendToFlutter = (event, args) => window.__sent.push([event, args]);
    window.bridge.applyLayout(name);
    window.bridge.setMessages(JSON.stringify(['char', 'user'].map((role, i) => ({
      id: 'm' + i, role, text: 'The rain has not let up since dusk. '.repeat(6),
      timestamp: 1767225600000, isUser: role === 'user', isAssistant: role === 'char',
      displayName: 'The Lantern Keeper Who Never Forgot A Single Traveller',
      genTime: '4.0s', tokens: 120,
    }))));
  }, layout);
  await page.waitForTimeout(200);
}

const section = (page, id) => page.locator(`.message-section[data-message-id="${id}"]`);

for (const layout of ['default', 'janitor']) {
  test(`${layout}: one menu button, no row of actions or stats`, async ({ page }) => {
    await open(page, layout);
    for (const id of ['m0', 'm1']) {
      const message = section(page, id);
      await expect(message).toHaveClass(/layout-default/);
      await expect(message.locator('.msg-header-menu')).toBeVisible();
      for (const part of ['.msg-copy-btn', '.msg-edit-btn', '.msg-delete-btn', '.msg-time', '.header-idx']) {
        await expect(message.locator(part)).toBeHidden();
      }
    }
    // A long name gives way to the button instead of pushing it off screen.
    const button = await section(page, 'm0').locator('.msg-header-menu').boundingBox();
    expect(button.x + button.width).toBeLessThanOrEqual(390);

    await section(page, 'm0').locator('.msg-header-menu').click();
    const sent = await page.evaluate(() =>
      window.__sent.filter(([event]) => event === 'onMessageContext').length);
    expect(sent).toBe(1);
  });
}

const background = (page, id) =>
  section(page, id).evaluate((el) => getComputedStyle(el).backgroundColor);

const textLeft = (page, id) =>
  section(page, id).evaluate((el) => ({
    avatar: el.querySelector('.msg-avatar').getBoundingClientRect(),
    body: el.querySelector('.msg-content-stack').getBoundingClientRect(),
  })).then(({ avatar, body }) => ({ avatar: avatar.left, body: body.left }));

test('default: the reader\'s turns sit on a band, text at full width', async ({ page }) => {
  await open(page, 'default');
  expect(await background(page, 'm1')).not.toBe(await background(page, 'm0'));
  const left = await textLeft(page, 'm0');
  expect(left.body).toBeCloseTo(left.avatar, 0);
});

test('janitor: no band, text starts beside the avatar', async ({ page }) => {
  await open(page, 'janitor');
  expect(await background(page, 'm1')).toBe(await background(page, 'm0'));
  const left = await textLeft(page, 'm0');
  expect(left.body - left.avatar).toBeCloseTo(48, 0);
});

test('switching layouts leaves no class of the last one behind', async ({ page }) => {
  await open(page, 'janitor');
  await page.evaluate(() => window.bridge.applyLayout('bubble'));
  await expect(section(page, 'm0')).toHaveClass(/layout-bubble/);
  await expect(section(page, 'm0')).not.toHaveClass(/layout-(janitor|default)/);
  await page.evaluate(() => window.bridge.applyLayout('default'));
  await expect(section(page, 'm0')).not.toHaveClass(/layout-(janitor|bubble)/);
});

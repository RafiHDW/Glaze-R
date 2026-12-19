// A streaming reply keeps the part that has not changed.
//
// Every chunk carries the whole reply so far, and each used to replace the
// whole body: the cost of a chunk grew with the reply, and whatever the reader
// had opened in it closed again. Only the growing end is written now, so what
// must hold is that the result is the one a full write gives.
import { test, expect } from '@playwright/test';
import { cards, prefixes } from '../corpus/cards.js';
import { openHarness, render, html } from './harness.js';

test.beforeEach(async ({ page }) => {
  await openHarness(page);
});

/** The markup, without the clock an image placeholder is stamped with. */
const markup = async (page) => (await html(page)).replace(/data-start="\d+"/g, '');

for (const allowMessageScripts of [true, false]) {
  test(`every corpus card streams to the markup of a full write (scripts ${allowMessageScripts ? 'on' : 'off'})`, async ({ page }) => {
    for (const entry of cards) {
      // Written whole on every chunk, and its script may still be working.
      if (allowMessageScripts && /<script/i.test(entry.text)) continue;
      await render(page, '', { isTyping: true });
      for (const prefix of [...prefixes(entry.text, 12), entry.text]) {
        await render(page, prefix, { isTyping: true, continues: true, allowMessageScripts });
      }
      const streamed = await markup(page);
      await render(page, entry.text, { isTyping: true, allowMessageScripts });
      expect(streamed, entry.id).toBe(await markup(page));
    }
  });
}

test('finished parts stay, with what the reader opened in them', async ({ page }) => {
  const start = '<style>.a{color:red}</style><div class="a">' +
    '<details><summary>more</summary><p>inside</p></details><p>first</p>';
  await render(page, start, { isTyping: true });
  await page.evaluate(() => {
    const root = window.harness.currentRoot();
    window.__kept = [root.querySelector('style'), root.querySelector('details')];
    window.__kept[1].open = true;
  });
  await render(page, `${start}<p>second *word*</p><p>thi`, { isTyping: true, continues: true });
  const after = await page.evaluate(() => {
    const root = window.harness.currentRoot();
    return {
      style: root.querySelector('style') === window.__kept[0],
      details: root.querySelector('details') === window.__kept[1],
      open: root.querySelector('details').open,
      text: root.querySelector('.a').textContent,
      em: root.querySelectorAll('.a em').length,
    };
  });
  expect(after).toEqual({
    style: true, details: true, open: true, text: 'moreinsidefirstsecond wordthi', em: 1,
  });
});

test('a reply that is replaced, not continued, shows only the new text', async ({ page }) => {
  await render(page, '<div><b>one</b> two</div>\n\nthree', { isTyping: true });
  await render(page, 'fresh start', { isTyping: true, continues: true });
  expect(await page.evaluate(() => window.harness.text().trim())).toBe('fresh start');
});

test('warming a message formats it without touching the page', async ({ page }) => {
  await page.goto('/assets/chat_webview/index.html');
  await page.waitForFunction(() => !!window.bridge);
  const state = await page.evaluate(() => {
    const { formatter } = window.bridge.renderer;
    const before = document.getElementById('chat-container').innerHTML;
    window.bridge.warmMessage(JSON.stringify({ text: 'a *b*', reasoning: 'c', isUser: false }));
    return {
      size: formatter.cache.size,
      same: document.getElementById('chat-container').innerHTML === before,
    };
  });
  expect(state).toEqual({ size: 2, same: true });
});

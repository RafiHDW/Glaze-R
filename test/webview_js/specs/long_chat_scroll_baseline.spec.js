// Long-chat scroll & memory baseline for the virtualised WebView message list.
//
// Measures initial page load, 1,000-message cold render, sustained upward
// wheel scrolling, programmatic jump settle, incremental prepend paging, and
// streaming tail updates — recording timing and DOM/virtual-item retention
// before any chat-chrome or layout redesign lands.
import { test, expect } from '@playwright/test';

const PAGE = '/assets/chat_webview/index.html';
const LONG_CHAT_COUNT = 1000;
const PAGE_SIZE = 20;

const BASE_TIMESTAMP = 1767225600000;

function makeMessage({
  id,
  role,
  text,
  timestamp,
  isTyping = false,
  isGenerating = false,
}) {
  const isUser = role === 'user';
  return {
    id,
    role,
    text,
    timestamp,
    isUser,
    isAssistant: !isUser,
    isSystem: false,
    displayName: isUser ? 'You' : 'Alice',
    isError: false,
    isHidden: false,
    isTyping,
    isGenerating,
    isPostGenRunning: false,
  };
}

function buildCorpus(from, to) {
  const msgs = [];
  for (let i = from; i < to; i++) {
    const role = i % 2 === 1 ? 'user' : 'assistant';
    let text;
    if (role === 'user') {
      text = `User turn ${i}: "Wait—what happened at the eastern gate?" ` +
        'She checks the lantern and steps closer. '.repeat(1 + (i % 3));
    } else if (i % 10 === 0) {
      text = `<think>Evaluating scene continuity for turn ${i} and checking character inventory.</think>\n` +
        `Assistant turn ${i}: The rain drums against the iron awning.\n\n` +
        '```json\n{"scene": ' + i + ', "mood": "tense"}\n```\n\n' +
        'He slides the brass key across the wet table. '.repeat(6);
    } else {
      text = `Assistant turn ${i}: *A low hum vibrates under the floorboards.* ` +
        '"Keep your voice down," he murmurs, eyes fixed on the corridor. ' +
        'Shadows lengthen across the cracked plaster as distant footsteps echo. '.repeat(3 + (i % 6));
    }
    msgs.push(
      makeMessage({
        id: `m${i}`,
        role,
        text,
        timestamp: BASE_TIMESTAMP + i * 60000,
      }),
    );
  }
  return msgs;
}

const measureBridgeCall = (page, method, json) =>
  page.evaluate(
    ([fn, payload]) => {
      const t0 = performance.now();
      window.bridge[fn](payload);
      return Math.round((performance.now() - t0) * 10) / 10;
    },
    [method, json],
  );

async function bootChat(page, viewport = { width: 412, height: 915 }) {
  await page.setViewportSize(viewport);
  await page.goto(PAGE);
  await page.waitForFunction(() => !!window.bridge && !!window.bridge.virtualList);
}

const listSnapshot = (page) =>
  page.evaluate(() => {
    const vl = window.bridge.virtualList;
    const c = vl.container;
    const view = c.getBoundingClientRect();
    const mounted = [...c.querySelectorAll(':scope > .message-section')];
    const inViewIds = [];
    const ids = [];
    for (const el of mounted) {
      ids.push(el.dataset.messageId);
      const r = el.getBoundingClientRect();
      if (r.height > 0 && r.bottom > view.top && r.top < view.bottom) {
        inViewIds.push(el.dataset.messageId);
      }
    }
    const heapMb = performance.memory
      ? Math.round((performance.memory.usedJSHeapSize / (1024 * 1024)) * 10) / 10
      : null;
    const messageItems = vl.items.filter((it) => it.el && it.el.classList.contains('message-section')).length;
    return {
      totalItems: vl.items.length,
      messageItems,
      retainedNodes: vl.itemMap.size,
      mountedNodes: mounted.length,
      inView: inViewIds.length,
      inViewIds,
      ids,
      scrollTop: Math.round(c.scrollTop),
      scrollHeight: Math.round(c.scrollHeight),
      clientHeight: Math.round(c.clientHeight),
      pinnedToBottom: vl._pinnedToBottom,
      totalDomNodes: document.querySelectorAll('*').length,
      heapMb,
    };
  });

const probePrependAnchor = (page, anchorId = null) =>
  page.evaluate((targetId) => {
    const c = window.bridge.virtualList.container;
    const view = c.getBoundingClientRect();
    const rows = [...c.querySelectorAll(':scope > .message-section')];
    if (targetId === null) {
      const anchor = rows.find((r) => r.getBoundingClientRect().bottom > view.top + 1);
      return anchor
        ? { id: anchor.dataset.messageId, top: anchor.getBoundingClientRect().top - view.top }
        : null;
    }
    const el = rows.find((r) => r.dataset.messageId === targetId);
    const inView = rows.filter((r) => {
      const b = r.getBoundingClientRect();
      return b.height > 0 && b.bottom > view.top && b.top < view.bottom;
    }).length;
    return { inView, top: el ? el.getBoundingClientRect().top - view.top : null };
  }, anchorId);

test.describe('Long-chat scroll baseline', () => {
  test.setTimeout(60_000);

  test('baseline: 20-message initial page and 1000-message scroll/jump/stream', async ({
    page,
  }) => {
    await bootChat(page);

    // 1) Initial 20-message page open (matches ChatState.initialPageSize + initializer scrollToBottom).
    const initialJson = JSON.stringify(
      buildCorpus(LONG_CHAT_COUNT - PAGE_SIZE, LONG_CHAT_COUNT),
    );
    const initialRenderMs = await measureBridgeCall(page, 'setMessages', initialJson);
    await page.evaluate(() => window.bridge.scrollToBottom('auto'));

    const initialSnap = await listSnapshot(page);
    expect(initialSnap.messageItems).toBe(PAGE_SIZE);
    expect(initialSnap.totalItems).toBeGreaterThanOrEqual(PAGE_SIZE);
    expect(initialSnap.inView).toBeGreaterThan(0);
    expect(initialSnap.pinnedToBottom).toBe(true);

    // 2) Full 1,000-message load (measures worst-case itemMap retention + DOM window).
    const fullJson = JSON.stringify(buildCorpus(0, LONG_CHAT_COUNT));
    const cold1000Ms = await measureBridgeCall(page, 'setMessages', fullJson);
    await page.evaluate(() => window.bridge.scrollToBottom('auto'));

    const loadedSnap = await listSnapshot(page);
    expect(loadedSnap.messageItems).toBe(LONG_CHAT_COUNT);
    expect(loadedSnap.retainedNodes).toBeGreaterThanOrEqual(LONG_CHAT_COUNT);
    expect(loadedSnap.mountedNodes).toBeLessThan(120);
    expect(loadedSnap.inView).toBeGreaterThan(0);

    // 3) 25-step upward wheel fling across the 1,000-message chat.
    await page.mouse.move(206, 450);
    const stepTimes = [];
    const scrollProblems = [];
    for (let step = 0; step < 25; step++) {
      const t0 = Date.now();
      await page.mouse.wheel(0, -1400);
      await page.waitForTimeout(45);
      stepTimes.push(Date.now() - t0);
      const snap = await listSnapshot(page);
      if (snap.inView === 0) {
        scrollProblems.push(`step ${step}: blank viewport at scrollTop=${snap.scrollTop}`);
      }
      const unique = new Set(snap.ids);
      if (unique.size !== snap.ids.length) {
        scrollProblems.push(`step ${step}: duplicate mounted rows`);
      }
    }
    expect(scrollProblems).toEqual([]);

    // 4) Programmatic jump to middle message + top + bottom.
    const jumpT0 = Date.now();
    await page.evaluate(() => {
      window.bridge.scrollToMessage('m500', true);
    });
    await page.waitForFunction(() => !window.bridge.virtualList._settleActive);
    const jumpMs = Date.now() - jumpT0;
    const midSnap = await listSnapshot(page);
    expect(midSnap.inViewIds).toContain('m500');

    await page.evaluate(() => window.bridge.scrollToTop());
    await page.waitForTimeout(300);
    const topSnap = await listSnapshot(page);
    expect(topSnap.inView).toBeGreaterThan(0);
    expect(topSnap.scrollTop).toBeLessThan(20);

    await page.evaluate(() => window.bridge.scrollToBottom('auto'));
    const bottomSnap = await listSnapshot(page);
    expect(bottomSnap.inView).toBeGreaterThan(0);
    expect(bottomSnap.pinnedToBottom).toBe(true);

    // 5) Streaming chunk updates on a 1,000-message list keep bottom pin intact.
    const streamPayload = (text) =>
      JSON.stringify(
        makeMessage({
          id: '__streaming__',
          role: 'assistant',
          text,
          timestamp: BASE_TIMESTAMP + LONG_CHAT_COUNT * 60000,
          isTyping: true,
          isGenerating: true,
        }),
      );

    await page.evaluate((json) => window.bridge.appendMessage(json), streamPayload('Thinking...'));
    const chunkTimes = [];
    let accumulated = '';
    for (let c = 0; c < 10; c++) {
      accumulated += `Chunk ${c}: the rain keeps falling over the harbor district. `;
      const t0 = Date.now();
      await page.evaluate((json) => window.bridge.updateMessage(json), streamPayload(accumulated));
      await page.waitForTimeout(25);
      chunkTimes.push(Date.now() - t0);
    }
    const afterStreamSnap = await listSnapshot(page);
    expect(afterStreamSnap.pinnedToBottom).toBe(true);
    expect(afterStreamSnap.inView).toBeGreaterThan(0);

    const avgWheelMs = Math.round(stepTimes.reduce((a, b) => a + b, 0) / stepTimes.length);
    const maxWheelMs = Math.max(...stepTimes);
    const avgChunkMs = Math.round(chunkTimes.reduce((a, b) => a + b, 0) / chunkTimes.length);
    console.log(
      '[BASELINE_1000]',
      JSON.stringify({
        initial20RenderMs: initialRenderMs,
        cold1000RenderMs: cold1000Ms,
        mountedWindowAt1000: loadedSnap.mountedNodes,
        retainedDetachedNodes: loadedSnap.retainedNodes,
        totalDomNodesAt1000: loadedSnap.totalDomNodes,
        heapMb: loadedSnap.heapMb,
        avgWheelStepMs: avgWheelMs,
        maxWheelStepMs: maxWheelMs,
        jumpToMiddleMs: jumpMs,
        avgStreamChunkMs: avgChunkMs,
      }),
    );
  });

  test('baseline: 10-page prepend cascade (200 -> 400 messages) holds anchor', async ({
    page,
  }) => {
    await bootChat(page);

    await page.evaluate(
      (json) => window.bridge.setMessages(json),
      JSON.stringify(buildCorpus(800, 1000)),
    );
    await page.waitForTimeout(400);

    // Scroll to the top of the loaded 200-message window, then prepend 10 pages of 20.
    await page.evaluate(() => {
      window.bridge.virtualList.container.scrollTop = 240;
    });
    await page.waitForTimeout(250);

    const prependLatencies = [];
    let maxAnchorDriftPx = 0;
    for (let p = 1; p <= 10; p++) {
      const start = 800 - p * PAGE_SIZE;
      const before = await probePrependAnchor(page);
      expect(before).not.toBeNull();

      const sliceJson = JSON.stringify(buildCorpus(start, start + PAGE_SIZE));
      prependLatencies.push(await measureBridgeCall(page, 'prependMessages', sliceJson));
      await page.waitForTimeout(120);

      const after = await probePrependAnchor(page, before.id);

      expect(after.inView).toBeGreaterThan(0);
      expect(after.top).not.toBeNull();
      const drift = Math.abs(after.top - before.top);
      if (drift > maxAnchorDriftPx) maxAnchorDriftPx = Math.round(drift * 10) / 10;
      expect(drift).toBeLessThan(4);
    }

    const avgPrependMs = Math.round(
      (prependLatencies.reduce((a, b) => a + b, 0) / prependLatencies.length) * 10,
    ) / 10;
    console.log(
      '[BASELINE_PREPEND]',
      JSON.stringify({
        pagesPrepended: 10,
        finalLoadedCount: 400,
        avgPrependMs,
        maxPrependMs: Math.max(...prependLatencies),
        maxAnchorDriftPx,
      }),
    );
  });
});

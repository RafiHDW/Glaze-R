// Docs reader: #<page> opens site/docs/<page>.en.md, #<page>/<heading> one of
// its headings. The Markdown renderer is the one the old site used, trimmed:
// source is escaped first, so a page can never inject markup of its own.
(() => {
  const pages = [...document.querySelectorAll('#toc a')].map((a) => ({
    slug: a.getAttribute('href').slice(1),
    title: a.textContent,
    group: a.closest('ul').previousElementSibling.textContent,
    link: a,
  }));
  const titleEl = document.getElementById('title');
  const crumbEl = document.getElementById('crumb');
  const bodyEl = document.getElementById('body');
  const docEl = document.getElementById('doc');
  const tocBox = document.getElementById('tocBox');
  const cache = new Map();

  const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
  const ext = 'target="_blank" rel="noopener"';

  function mdInline(text) {
    const code = [];
    return esc(text)
      .replace(/`([^`]+)`/g, (_, c) => `\u0000${code.push(c) - 1}\u0000`)
      .replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, (_, label, url) =>
        /^(https?:|mailto:|#)/.test(url) ? `<a href="${url}" ${url.startsWith('#') ? '' : ext}>${label}</a>` : label)
      .replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>')
      .replace(/(^|[^*\w])\*([^*\s][^*]*)\*(?!\w)/g, '$1<em>$2</em>')
      .replace(/(^|[^_\w])_([^_\s][^_]*)_(?!\w)/g, '$1<em>$2</em>')
      .replace(/ {2,}\n/g, '<br>')
      .replace(/\u0000(\d+)\u0000/g, (_, i) => `<code>${code[i]}</code>`);
  }

  const headingId = (html) => html.replace(/<[^>]+>/g, '').replace(/&[a-z#0-9]+;/g, '')
    .toLowerCase().replace(/[^\p{L}\p{N}]+/gu, '-').replace(/^-+|-+$/g, '');

  function tableCells(line) {
    const cells = [];
    let cell = '';
    let code = false;
    for (const ch of line.trim().replace(/^\||\|$/g, '')) {
      if (ch === '`') code = !code;
      if (ch === '|' && !code) { cells.push(cell.trim()); cell = ''; } else cell += ch;
    }
    cells.push(cell.trim());
    return cells;
  }

  function md(src) {
    const lines = src.replace(/\r\n?/g, '\n').split('\n');
    const out = [];
    let i = 0;
    const isBlockStart = (l) => /^(#{1,6} |> ?|[-*] |\d+\. |---+\s*$|```|\||\s*$)/.test(l);
    while (i < lines.length) {
      const line = lines[i];
      if (!line.trim()) { i++; continue; }
      let m;
      if (/^```/.test(line)) {
        const code = [];
        i++;
        while (i < lines.length && !/^```\s*$/.test(lines[i])) code.push(lines[i++]);
        i++;
        out.push(`<pre><code>${esc(code.join('\n'))}</code></pre>`);
      } else if (/^\|/.test(line) && /^\|?[\s:|-]+\|?\s*$/.test(lines[i + 1] || '') && lines[i + 1].includes('-')) {
        const head = tableCells(line);
        i += 2;
        const rows = [];
        while (i < lines.length && /^\|/.test(lines[i])) rows.push(tableCells(lines[i++]));
        out.push(`<div class="table-wrap"><table><thead><tr>${head.map((c) => `<th>${mdInline(c)}</th>`).join('')}</tr></thead>`
          + `<tbody>${rows.map((r) => `<tr>${r.map((c) => `<td>${mdInline(c)}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`);
      } else if ((m = line.match(/^(#{1,6}) +(.*)$/))) {
        const level = Math.min(Math.max(m[1].length, 2), 6);
        const text = mdInline(m[2]);
        out.push(`<h${level} id="${headingId(text)}">${text}</h${level}>`);
        i++;
      } else if (/^---+\s*$/.test(line)) {
        out.push('<hr>');
        i++;
      } else if (/^> ?/.test(line)) {
        const quote = [];
        while (i < lines.length && /^> ?/.test(lines[i])) quote.push(lines[i++].replace(/^> ?/, ''));
        out.push(`<blockquote>${md(quote.join('\n'))}</blockquote>`);
      } else if (/^([-*]|\d+\.) /.test(line)) {
        const ordered = /^\d+\. /.test(line);
        const items = [];
        while (i < lines.length && /^([-*]|\d+\.) /.test(lines[i])) {
          let item = lines[i++].replace(/^([-*]|\d+\.) /, '');
          while (i < lines.length && /^ {2,}\S/.test(lines[i])) item += '\n' + lines[i++].trim();
          items.push(`<li>${mdInline(item)}</li>`);
        }
        out.push(`<${ordered ? 'ol' : 'ul'}>${items.join('')}</${ordered ? 'ol' : 'ul'}>`);
      } else {
        const para = [line];
        i++;
        while (i < lines.length && !isBlockStart(lines[i])) para.push(lines[i++]);
        out.push(`<p>${mdInline(para.join('\n'))}</p>`);
      }
    }
    return out.join('\n');
  }

  // Heading links inside a page point at "#<page>/<heading>"; give the
  // heading elements ids the router can find.
  const anchorId = (slug, id) => `${slug}/${id}`;

  function pager(index) {
    const prev = pages[index - 1];
    const next = pages[index + 1];
    const a = (p, cls, label) => p ? `<a class="${cls}" href="#${p.slug}"><small>${label}</small>${esc(p.title)}</a>` : '<span style="flex:1"></span>';
    return `<nav class="pager" aria-label="More pages">${a(prev, 'prev', 'Previous')}${a(next, 'next', 'Next')}</nav>`;
  }

  async function show() {
    const [slug, anchor] = decodeURIComponent(location.hash.slice(1)).split('/');
    const index = Math.max(0, pages.findIndex((p) => p.slug === slug));
    const page = pages[index];
    pages.forEach((p) => p.link.removeAttribute('aria-current'));
    page.link.setAttribute('aria-current', 'page');
    titleEl.textContent = page.title;
    crumbEl.textContent = page.group;
    document.title = `${page.title} · ${page.group} · Gokko docs`;

    if (!cache.has(page.slug)) {
      bodyEl.innerHTML = '<p>Loading…</p>';
      try {
        const res = await fetch(`docs/${page.slug}.en.md`);
        if (!res.ok) throw new Error(res.status);
        cache.set(page.slug, md(await res.text()));
      } catch {
        bodyEl.innerHTML = `<p>This page didn't load. Read it on <a href="https://github.com/RafiHDW/Gokko/blob/main/site/docs/${page.slug}.en.md">GitHub</a> instead.</p>`;
        return;
      }
    }
    bodyEl.innerHTML = cache.get(page.slug) + pager(index);
    bodyEl.querySelectorAll('h2[id], h3[id], h4[id]').forEach((h) => { h.id = anchorId(page.slug, h.id); });

    if (narrow.matches) tocBox.open = false;
    const target = anchor && document.getElementById(anchorId(page.slug, anchor));
    if (target) target.scrollIntoView({ block: 'start' });
    else if (show.ran) { window.scrollTo(0, 0); docEl.focus({ preventScroll: true }); }
    show.ran = true;
  }

  // On a phone the page list folds away; on a wide screen it is always open.
  const narrow = matchMedia('(max-width: 860px)');
  tocBox.open = !narrow.matches;
  narrow.addEventListener('change', () => { tocBox.open = !narrow.matches; });
  addEventListener('hashchange', show);
  show();
})();

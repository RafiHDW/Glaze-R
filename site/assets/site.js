// Gokko's opening lines. The first is in the HTML, so the page reads the same
// without this script; this only adds the next lines and the typed reveal.
(() => {
  const box = document.getElementById('textbox');
  const line = document.getElementById('line');
  const counter = document.getElementById('counter');
  if (!box || !line) return;

  const lines = [
    line.textContent,
    'Bring your characters along. I read SillyTavern cards, presets and lorebooks, and you can browse JanitorAI, Chub and Datacat right inside me.',
    'Connect your own API and you can start chatting. No Gokko account needed.',
    "That's me. Scroll down for the common questions, or keep tapping to hear it again.",
  ];
  const still = matchMedia('(prefers-reduced-motion: reduce)');
  let index = 0;
  let timer = 0;
  let shown = 0;

  counter.hidden = false;
  const setCounter = () => { counter.textContent = `${index + 1} / ${lines.length}`; };
  setCounter();

  // Typed reveal: the whole line is laid out from the start (the rest is
  // transparent), so the box never changes height while it types.
  function type(text) {
    clearInterval(timer);
    if (still.matches) { line.textContent = text; box.classList.remove('typing'); return; }
    shown = 0;
    box.classList.add('typing');
    const draw = () => {
      line.innerHTML = '';
      line.append(text.slice(0, shown));
      const rest = document.createElement('span');
      rest.className = 'hidden';
      rest.textContent = text.slice(shown);
      line.append(rest);
    };
    draw();
    timer = setInterval(() => {
      shown += 2;
      if (shown >= text.length) { clearInterval(timer); line.textContent = text; box.classList.remove('typing'); return; }
      draw();
    }, 18);
  }

  function advance() {
    // A tap while typing finishes the line, as in any visual novel.
    if (box.classList.contains('typing')) {
      clearInterval(timer); line.textContent = lines[index]; box.classList.remove('typing'); return;
    }
    index = (index + 1) % lines.length;
    setCounter();
    type(lines[index]);
  }

  box.tabIndex = 0;
  box.setAttribute('aria-label', 'Gokko says. Press Enter for the next line.');
  box.addEventListener('click', (e) => { if (!e.target.closest('a, button')) advance(); });
  box.addEventListener('keydown', (e) => {
    if (e.target !== box) return;
    if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); advance(); }
  });
})();

// Runs before index.html's own script. Connects the web page to the iOS app.
// Swift prepends `const SAVED = "<json>" | null;` and wraps everything in a function.

const KEY = 'home-scouting-tracker:v1'; // must match STORAGE_KEY in index.html
const post = message => window.webkit.messageHandlers.app.postMessage(message);

window.HomeScoutingApp = true; // index.html adjusts its wording when this is set

// ---------- Storage: the app's file is the source of truth ----------
let latest = SAVED;
const { getItem, setItem } = Storage.prototype;
Storage.prototype.getItem = function (key) {
  return key === KEY ? latest : getItem.call(this, key);
};
Storage.prototype.setItem = function (key, value) {
  if (key !== KEY) return setItem.call(this, key, value);
  latest = String(value);
  post({ type: 'save', json: latest });
};

// iOS doesn't send `pagehide` when the app goes to the background, and that is
// what makes the page flush a pending save.
document.addEventListener('visibilitychange', () => {
  if (document.hidden) window.dispatchEvent(new Event('pagehide'));
});

// ---------- Back up: share sheet instead of a browser download ----------
const click = HTMLAnchorElement.prototype.click;
HTMLAnchorElement.prototype.click = function () {
  if (this.download && this.href.startsWith('blob:')) post({ type: 'export', name: this.download, json: latest });
  else click.call(this);
};

// ---------- Print: the app sends beforeprint/afterprint itself ----------
window.print = () => post({ type: 'print' });
for (const name of ['beforeprint', 'afterprint']) {
  window.addEventListener(name, e => { if (e.isTrusted) e.stopImmediatePropagation(); });
}

// ---------- Touch layout ----------
const style = document.createElement('style');
style.textContent = `
  :root { -webkit-text-size-adjust: 100%; }
  :root body { -webkit-tap-highlight-color: transparent; }
  @media screen {
    :root input[type="checkbox"] { width: 1.5rem; height: 1.5rem; }
    /* iOS date fields otherwise ignore their container's width. */
    :root input[type="date"] { -webkit-appearance: none; appearance: none; min-width: 0; max-width: 100%; min-height: 2rem; }
    :root .btn, :root .chip, :root .tab { min-height: 2.1rem; }
    :root nav#mainNav a { padding: 0.45rem 0.6rem; }
    :root .icon-btn { min-width: 2.2rem; min-height: 2.2rem; }
  }`;
document.documentElement.appendChild(style);

// Without this, iOS zooms the page every time a small text field gets focus.
document.addEventListener('DOMContentLoaded', () => {
  document.querySelector('meta[name="viewport"]').content = 'width=device-width, initial-scale=1, maximum-scale=1';
});

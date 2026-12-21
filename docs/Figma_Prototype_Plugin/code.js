// SubTrack Prototype Builder
// Finds the 10 SubTrack screens on your "Prototype" page, adds invisible
// hotspots and links them with animations. Safe to run again: it removes
// the hotspots it made last time ("hs-…" layers) before adding new ones.

// ---------- 1. How each screen is recognised ----------
// First by a piece of text that only that screen contains, then by its name.
const SCREENS = [
  { id: 1,  title: '01 Welcome',              text: 'Continue with Google',  names: ['welcome'] },
  { id: 2,  title: '02 Gmail permission',     text: 'Allow Gmail access',    names: ['permission', 'gmail'] },
  { id: 3,  title: '03 Scanning',             text: 'Scanning your inbox',   names: ['scan'] },
  { id: 4,  title: '04 Home list',            text: 'Sorted by next renewal', names: ['home list', 'home_list', 'list view'] },
  { id: 5,  title: '05 Home categories',      text: 'Spend by category',     names: ['home categor', 'home_categor', 'category view'] },
  { id: 6,  title: '06 Category detail',      text: 'UPCOMING RENEWALS',     names: ['category detail', 'category_detail'] },
  { id: 7,  title: '07 Subscription detail',  text: 'Mark as cancelled',     names: ['subscription detail', 'subscription_detail'] },
  { id: 8,  title: '08 Add edit',             text: 'Save subscription',     names: ['add', 'edit'] },
  { id: 9,  title: '09 Settings',             text: 'INBOX SCAN',            names: ['settings'] },
  { id: 10, title: '10 Content overlap',      text: 'AVAILABLE ON BOTH',     names: ['overlap'] },
];

// ---------- 2. The links (positions are for a 360 x 800 screen) ----------
// [from, hotspot name, x, y, w, h, to ('BACK' = go back), animation]
const LINKS = [
  [1, 'hs-continue-google', 24, 640, 312, 54, 2, 'slideLeft'],
  [1, 'hs-add-manually', 60, 710, 240, 28, 8, 'moveUp'],
  [2, 'hs-back', 8, 32, 40, 40, 'BACK', null],
  [2, 'hs-allow-gmail', 24, 616, 312, 54, 3, 'dissolve'],
  [2, 'hs-not-now', 80, 694, 200, 28, 8, 'moveUp'],
  [4, 'hs-tab-categories', 182, 218, 158, 36, 5, 'smart'],
  [4, 'hs-netflix', 16, 344, 328, 72, 7, 'slideLeft'],
  [4, 'hs-fab-add', 288, 716, 56, 56, 8, 'moveUp'],
  [4, 'hs-settings', 312, 36, 36, 36, 9, 'slideLeft'],
  [5, 'hs-tab-list', 20, 218, 158, 36, 4, 'smart'],
  [5, 'hs-films', 188, 330, 156, 112, 6, 'slideLeft'],
  [5, 'hs-fab-add', 288, 716, 56, 56, 8, 'moveUp'],
  [5, 'hs-settings', 312, 36, 36, 36, 9, 'slideLeft'],
  [6, 'hs-back', 8, 32, 40, 40, 'BACK', null],
  [6, 'hs-netflix', 16, 212, 328, 72, 7, 'slideLeft'],
  [6, 'hs-compare-overlap', 24, 694, 312, 48, 10, 'slideLeft'],
  [7, 'hs-back', 8, 32, 40, 40, 'BACK', null],
  [7, 'hs-edit', 312, 36, 36, 36, 8, 'moveUp'],
  [7, 'hs-mark-cancelled', 100, 722, 160, 28, 4, 'dissolve'],
  [8, 'hs-close', 8, 32, 40, 40, 4, 'moveDown'],
  [8, 'hs-save-top', 296, 40, 56, 28, 4, 'moveDown'],
  [8, 'hs-save', 24, 700, 312, 54, 4, 'moveDown'],
  [9, 'hs-back', 8, 32, 40, 40, 'BACK', null],
  [9, 'hs-sign-out', 16, 662, 328, 56, 1, 'dissolve'],
  [10, 'hs-back', 8, 32, 40, 40, 'BACK', null],
];
// Screen 03 jumps to 04 by itself after this many milliseconds.
const SCAN_DELAY_MS = 2500;

// ---------- helpers ----------
const lower = (s) => (s || '').toLowerCase();

function hasText(node, wanted) {
  const w = lower(wanted);
  const t = node.findOne((n) => n.type === 'TEXT' && lower(n.characters).indexOf(w) !== -1);
  return !!t;
}

// Figma stores transition durations either in seconds or milliseconds depending
// on the version. Look at an interaction you made by hand (if any) to find out.
function detectDurationScale(page) {
  let scale = 1; // seconds
  page.findAll((n) => {
    const rs = n.reactions || [];
    for (const r of rs) {
      const acts = r.actions || (r.action ? [r.action] : []);
      for (const a of acts) {
        if (a && a.transition && typeof a.transition.duration === 'number' && a.transition.duration > 0) {
          scale = a.transition.duration > 20 ? 1000 : 1;
        }
      }
    }
    return false;
  });
  return scale;
}

function makeTransition(kind, scale) {
  const d = 0.3 * scale;
  switch (kind) {
    case 'slideLeft': return { type: 'SLIDE_IN', direction: 'LEFT', matchLayers: false, easing: { type: 'EASE_OUT' }, duration: d };
    case 'moveUp':    return { type: 'MOVE_IN', direction: 'TOP', matchLayers: false, easing: { type: 'EASE_OUT' }, duration: d };
    case 'moveDown':  return { type: 'MOVE_OUT', direction: 'BOTTOM', matchLayers: false, easing: { type: 'EASE_IN' }, duration: d };
    case 'dissolve':  return { type: 'DISSOLVE', easing: { type: 'EASE_OUT' }, duration: d };
    case 'smart':     return { type: 'SMART_ANIMATE', easing: { type: 'EASE_IN_AND_OUT' }, duration: d };
    case 'smartSlow': return { type: 'SMART_ANIMATE', easing: { type: 'EASE_IN_AND_OUT' }, duration: 0.5 * scale };
    default:          return null;
  }
}

function navigate(destId, kind, scale) {
  return { type: 'NODE', destinationId: destId, navigation: 'NAVIGATE', transition: makeTransition(kind, scale), preserveScrollPosition: false };
}

// An imported SVG sometimes arrives as a Group. Prototype screens must be Frames.
function groupToFrame(group) {
  const parent = group.parent;
  const index = parent.children.indexOf(group);
  const frame = figma.createFrame();
  frame.name = group.name;
  frame.x = group.x;
  frame.y = group.y;
  frame.resize(Math.max(1, group.width), Math.max(1, group.height));
  frame.fills = [];
  frame.clipsContent = true;
  parent.insertChild(index, frame);
  const gx = group.x, gy = group.y;
  for (const child of group.children.slice()) {
    const cx = child.x, cy = child.y;
    frame.appendChild(child);
    child.x = cx - gx;
    child.y = cy - gy;
  }
  if (!group.removed) group.remove();
  return frame;
}

async function findPrototypePage() {
  await figma.loadAllPagesAsync();
  const pages = figma.root.children;
  const named = pages.find((p) => lower(p.name).indexOf('prototype') !== -1);
  return named || figma.currentPage;
}

// ---------- main ----------
async function run() {
  const page = await findPrototypePage();
  await figma.setCurrentPageAsync(page);

  const candidates = page.children.filter((n) => n.type === 'FRAME' || n.type === 'GROUP' || n.type === 'COMPONENT');
  const found = {};
  const used = new Set();

  // a) by unique text
  for (const s of SCREENS) {
    const hit = candidates.find((n) => !used.has(n.id) && hasText(n, s.text));
    if (hit) { found[s.id] = hit; used.add(hit.id); }
  }
  // b) by name (for anything still missing)
  for (const s of SCREENS) {
    if (found[s.id]) continue;
    const num = String(s.id).padStart(2, '0');
    const hit = candidates.find((n) => {
      if (used.has(n.id)) return false;
      const nm = lower(n.name);
      return nm.startsWith(num) || nm.indexOf('_' + num + '_') !== -1 || s.names.some((k) => nm.indexOf(k) !== -1);
    });
    if (hit) { found[s.id] = hit; used.add(hit.id); }
  }

  const missing = SCREENS.filter((s) => !found[s.id]).map((s) => s.title);
  if (Object.keys(found).length === 0) {
    figma.closePlugin('No SubTrack screens found on page "' + page.name + '". Put the 10 MU_ screens on a page called "Prototype" and run again.');
    return;
  }

  // Groups -> Frames
  for (const id of Object.keys(found)) {
    if (found[id].type === 'GROUP') found[id] = groupToFrame(found[id]);
  }

  // Remove hotspots from a previous run and old interactions on the screens.
  for (const id of Object.keys(found)) {
    const f = found[id];
    for (const c of f.children.slice()) if (c.name.indexOf('hs-') === 0) c.remove();
    await f.setReactionsAsync([]);
  }

  const scale = detectDurationScale(page);
  let made = 0;
  const skipped = [];

  for (const [from, name, x, y, w, h, to, kind] of LINKS) {
    const frame = found[from];
    if (!frame) continue;
    if (to !== 'BACK' && !found[to]) { skipped.push(name + ' (target screen ' + to + ' missing)'); continue; }
    const sx = frame.width / 360, sy = frame.height / 800;
    const r = figma.createRectangle();
    frame.appendChild(r);
    r.name = name;
    r.x = Math.round(x * sx);
    r.y = Math.round(y * sy);
    r.resize(Math.max(1, Math.round(w * sx)), Math.max(1, Math.round(h * sy)));
    r.fills = [{ type: 'SOLID', color: { r: 1, g: 1, b: 1 }, opacity: 0 }];
    r.strokes = [];
    const action = to === 'BACK' ? { type: 'BACK' } : navigate(found[to].id, kind, scale);
    await r.setReactionsAsync([{ trigger: { type: 'ON_CLICK' }, actions: [action] }]);
    made++;
  }

  // Scanning screen: automatic jump to Home after a delay.
  if (found[3] && found[4]) {
    await found[3].setReactionsAsync([{
      trigger: { type: 'AFTER_TIMEOUT', timeout: SCAN_DELAY_MS },
      actions: [navigate(found[4].id, 'smartSlow', scale)],
    }]);
    made++;
  }

  // Tidy names so they are easy to read in the Layers panel.
  for (const s of SCREENS) if (found[s.id] && found[s.id].name.indexOf(String(s.id).padStart(2, '0')) === -1) found[s.id].name = s.title;

  // Flow starting point = Welcome (if Figma lets plugins set it).
  let startNote = '';
  if (found[1]) {
    try {
      page.flowStartingPoints = [{ nodeId: found[1].id, name: 'SubTrack' }];
    } catch (e) {
      startNote = ' Set the flow starting point on "01 Welcome" by hand.';
    }
  }

  figma.currentPage.selection = Object.keys(found).map((k) => found[k]);
  figma.viewport.scrollAndZoomIntoView(figma.currentPage.selection);

  let msg = 'SubTrack prototype ready: ' + made + ' links on ' + Object.keys(found).length + ' screens.';
  if (missing.length) msg += ' Missing screens: ' + missing.join(', ') + '.';
  if (skipped.length) msg += ' Skipped: ' + skipped.length + '.';
  msg += startNote + ' Press the Present (play) button to try it.';
  figma.closePlugin(msg);
}

run().catch((e) => figma.closePlugin('SubTrack Prototype Builder failed: ' + (e && e.message ? e.message : e)));

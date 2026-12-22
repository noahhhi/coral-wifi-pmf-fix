'use strict';

const byId = id => document.getElementById(id);
const query = byId('query');
const group = byId('group');
const grid = byId('grid');
const perPage = 12;
const count = number => number.toLocaleString('en-US');
const labels = {
  PRIORITY: ['legacy', 'Legacy check'],
  CORAL_RULE: ['fixed', 'Patched'],
  VDEV_BOTH: ['new', 'vdev · both peers'],
  CM_VDEV: ['new', 'New CM'],
  CHECK_BUILD: ['review', 'Check build'],
  REVIEW_REDBULL: ['review', 'Check JOIN'],
  REVIEW_MIXED: ['review', 'Check RSN'],
  VDEV_INTERSECTION: ['review', 'RSN intersection'],
  CHECK_MFPR: ['review', 'Check MFPR'],
  EARLY_FILTER: ['review', 'Early filter'],
  MIXED: ['review', 'Mixed'],
  OUTSIDE: ['other', 'Outside scope'],
  OTHER_DRIVER: ['other', 'Other driver'],
  ALT_BCM: ['other', 'Broadcom'],
  ALT_QCACLD2: ['other', 'qcacld-2.0'],
  NO_SOURCE: ['other', 'No matching source'],
};

function element(tag, text) {
  const node = document.createElement(tag);
  node.textContent = text;
  return node;
}

function link(text, url) {
  if (!url) return text;
  const a = element('a', text);
  a.href = url;
  return a;
}

function pair(name, note) {
  const box = document.createDocumentFragment();
  box.append(name || '—');
  if (note) box.append(element('small', note));
  return box;
}

function refs(entries) {
  const box = document.createDocumentFragment();
  for (const [text, url] of Object.entries(entries)) {
    if (url) box.append(link(text, url));
  }
  return box.hasChildNodes() ? box : '—';
}

function tagSearch(version) {
  return version ? link(version, '?view=tags&q=' + encodeURIComponent(version)) : '—';
}

function verdict(row) {
  const [category, label] = labels[row.path];
  if (row.codename === 'redfin' && row.path === 'REVIEW_REDBULL') {
    const report = link('Affected driver', '../optional-pmf.html#redfin');
    report.className = 'outcome legacy';
    return report;
  }
  if (row.codename === 'nio' && row.path === 'VDEV_BOTH') {
    const report = link('Unaffected · vdev', '../optional-pmf.html#nio');
    report.className = 'outcome new';
    return report;
  }
  const text = element('span', label);
  text.className = 'outcome ' + (category === 'fixed' ? 'new' : category);
  return text;
}

const views = {
  devices: {
    title: 'Devices', file: 'lineage-devices',
    search: r => [r.vendor, r.device, r.codename, r.soc, r.version, r.source_repo, r.branch],
    hint: 'Device, codename, SoC or driver',
    columns: ['Device', 'Code path', 'Driver / branch', 'Evidence'],
    cells: r => [
      pair(r.vendor + ' ' + r.device, r.codename),
      verdict(r), pair(r.version, r.branch),
      refs({Source: r.source, Kernel: '?view=kernels&q=' + encodeURIComponent(r.codename)}),
    ],
  },
  kernels: {
    title: 'Kernels', file: 'lineage-branches',
    search: r => [r.source_repo, r.kernel, r.codenames, r.version, r.branch, r.revision],
    hint: 'Search kernel repositories, codenames or drivers',
    columns: ['Kernel / branch', 'Code path', 'Driver / targets', 'Evidence'],
    cells: r => [
      pair(link(r.source_repo.replace('android_kernel_', ''), r.source), r.branch),
      verdict(r), pair(r.version, r.codenames),
      refs({JOIN: r.lim_join, Peer: r.peer, RSN: r.bip_write || r.vdev_caps, Config: r.config_evidence}),
    ],
  },
  ranges: {
    title: 'Driver ranges', file: 'qualcomm-families',
    hint: 'Search driver families or sampled endpoints',
    columns: ['Sampled endpoints', 'Code path', 'Commits / tags', 'Evidence'],
    cells: r => [
      r.family === '-' ? 'Unknown layout' : r.min_seen + ' – ' + r.max_seen, verdict(r),
      pair(r.commits + ' commits', r.tags + ' tags'),
      link('Matching tags', '?view=tags&family=' + encodeURIComponent(r.family) + '&status=' + r.status),
    ],
  },
  versions: {
    title: 'Versions', file: 'qualcomm-versions',
    hint: 'Search driver versions or example tags',
    columns: ['Driver', 'Code path', 'Commits / tags', 'Example tag'],
    cells: r => [
      tagSearch(r.version), verdict(r), pair(r.commits + ' commits', r.tags + ' tags'),
      link(r.sample_tag, '?view=tags&q=' + encodeURIComponent(r.sample_tag)),
    ],
  },
  tags: {
    title: 'Qualcomm tags', file: 'qualcomm-tags',
    hint: 'Search Qualcomm tags, driver versions or commit IDs',
    columns: ['Tag', 'Code path', 'Driver / commit', 'Evidence'],
    cells: r => [r.tag, verdict(r), pair(r.version, r.commit.slice(0, 12)), link('Source', r.url)],
  },
  platforms: {
    title: 'LA.UM branches', file: 'la-um',
    hint: 'Search platforms or release lines',
    columns: ['Release line', 'Code path', 'Sampled tags', 'Revisions'],
    cells: r => [
      pair(r.line, r.platform), verdict(r), pair(r.first_tag, r.last_tag),
      refs({First: r.first_src, Last: r.last_src}),
    ],
  },
};

// The snapshot has one record per line. Fields may contain commas and escaped quotes.
function parse(text) {
  const lines = text.trim().split(/\r?\n/);
  const keys = lines.shift().split(',');
  return lines.map(line => {
    const values = [];
    for (const match of line.matchAll(/(?:^|,)(?:"((?:[^"]|"")*)"|([^,]*))/g)) {
      values.push(match[1] === undefined ? match[2] : match[1].replaceAll('""', '"'));
    }
    if (values.length !== keys.length) throw new Error('Unexpected CSV layout');
    const row = Object.fromEntries(keys.map((key, i) => [key, values[i]]));
    row.path = row.tier || row.status || row.result;
    row.search = (view.search ? view.search(row) : values).join(' ').toLowerCase();
    return row;
  });
}

const params = new URLSearchParams(location.search);
const current = Object.hasOwn(views, params.get('view')) ? params.get('view') : 'devices';
const view = views[current];
const file = 'data/' + view.file + '.csv';
let rows = [];
let page = 0;
let family = params.get('family');
let status = params.get('status');

function refresh() {
  const terms = query.value.toLowerCase().trim().split(/\s+/);
  const filtered = rows.filter(r =>
    (!family || (r.version ? r.version.split('.').slice(0, 3).join('.') : '-') === family) &&
    (!status || r.path === status) &&
    (!group.value || labels[r.path][0] === group.value) &&
    terms.every(term => r.search.includes(term)));
  const first = page * perPage;
  const body = grid.tBodies[0];
  body.replaceChildren();
  for (const record of filtered.slice(first, first + perPage)) {
    const tr = body.insertRow();
    for (const cell of view.cells(record)) tr.insertCell().append(cell);
  }
  if (!filtered.length) {
    const cell = body.insertRow().insertCell();
    cell.colSpan = 4;
    cell.className = 'empty';
    cell.textContent = 'No matches. Try a shorter search or reset the filters.';
  }
  const detail = family && status ? ' · ' + family + ' · ' + labels[status][1] : '';
  byId('count').textContent = count(filtered.length) + ' of ' + count(rows.length) + detail;
  byId('page').textContent = filtered.length ? (first + 1) + '–' + Math.min(first + perPage, filtered.length) : '';
  byId('back').disabled = page === 0;
  byId('next').disabled = first + perPage >= filtered.length;
  const state = new URLSearchParams({view: current});
  for (const [key, value] of Object.entries({q: query.value, group: group.value, family, status})) {
    if (value) state.set(key, value);
  }
  if (location.protocol.startsWith('http')) history.replaceState(null, '', '?' + state);
}

function move(delta) {
  page += delta;
  refresh();
  byId('filters').scrollIntoView({block: 'start'});
}

function filter() {
  family = status = null;
  page = 0;
  refresh();
}

async function start() {
  for (const [key, item] of Object.entries(views)) {
    const a = link(item.title, '?view=' + key);
    if (key === current) a.setAttribute('aria-current', 'page');
    byId('views').append(a);
  }
  query.placeholder = view.hint;
  query.value = params.get('q') || '';
  group.value = params.get('group') || '';
  if (!Object.hasOwn(labels, status)) status = null;
  byId('raw').href = file;
  const header = grid.tHead.insertRow();
  for (const name of view.columns) header.append(element('th', name));
  byId('listing').hidden = true;
  const response = await fetch(file);
  if (!response.ok) throw new Error('Could not load ' + file);
  rows = parse(await response.text());
  // Keep the report's examples together on the first page.
  if (current === 'devices') {
    const examples = ['coral', 'nio', 'fajita', 'akatsuki', 'chiron', 'redfin', 'beryllium'];
    const order = new Map(examples.map((name, i) => [name, i]));
    const rank = r => order.get(r.codename) ?? examples.length;
    rows.sort((a, b) => rank(a) - rank(b));
  }
  query.addEventListener('input', filter);
  group.addEventListener('change', filter);
  byId('filters').addEventListener('submit', e => e.preventDefault());
  byId('filters').addEventListener('reset', e => {
    e.preventDefault();
    query.value = group.value = '';
    filter();
  });
  byId('back').onclick = () => move(-1);
  byId('next').onclick = () => move(1);
  refresh();
  byId('listing').hidden = false;
}

start().catch(error => {
  byId('count').textContent = 'Table unavailable. Open the CSV directly.';
  console.error(error);
});

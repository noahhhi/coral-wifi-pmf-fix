'use strict';

const $ = id => document.getElementById(id);
const order = ['patched-1', 'stock-1', 'stock-2', 'patched-2'];
const languages = Array.from(document.querySelectorAll('[data-zh]'), el => [el, el.textContent]);
const query = new URL(location.href);
const initial = query.searchParams.get('lang') || navigator.language;
let zh = initial.toLowerCase().startsWith('zh');
let dir = 'down';
const tr = (en, cn) => zh ? cn : en;
const median = values => [...values].sort((a,b) => a-b)[1];
const rate = (name, d) => median(measurements[name][d].map(r => r[0])).toFixed(1);
const count = (name, d) => median(measurements[name][d].map(r => r[1] / r[2])).toFixed(2);
const driver = key => key.startsWith('stock') ? tr('Stock', '原版') : tr('Patched', '修复版');
const label = key => driver(key) + ' ' + key.slice(-1);
const number = n => n.toLocaleString('en-US');
const table = (head, rows) => '<table><thead><tr>' +
  head.map(s => '<th scope="col">' + s + '</th>').join('') +
  '</tr></thead><tbody>' + rows.join('') + '</tbody></table>';

function renderChart() {
  const down = dir === 'down';
  $('down').setAttribute('aria-pressed', String(down));
  $('up').setAttribute('aria-pressed', String(!down));
  const counter = down ? 'RX' : 'TX';
  const rows = order.map((name,i) => {
    const value = rate(name,dir);
    const cls = name.startsWith('stock') ? 'stock' : 'patched';
    return '<div class="plotrow ' + cls + (i===2 ? ' divider' : '') + '">' +
      '<b>' + driver(name) + '<small>' + name.slice(-1) + '</small></b>' +
      '<div class="track" aria-hidden="true"><i style="--bar:' + value/8 + '%"></i></div>' +
      '<span class="n">' + value + '</span><span class="n">' + count(name,dir) + '</span></div>';
  });
  $('chart').innerHTML = '<div class="plotrow top"><span>' + tr('Driver','驱动') +
    '</span><span></span><span>Mbps</span><span>' + counter + tr(' ratio',' 比值') + '</span></div>' +
    rows.join('') + '<div class="axis" aria-hidden="true">' +
    [0,200,400,600,800].map(n=>'<span>'+n+'</span>').join('') + '</div>';
  $('ratio').textContent = tr('Medians of three runs per row. Each pair used the same hotspot across a driver change. ',
    '每行取三轮中位数。每对数据在同一热点上切换驱动。') +
    counter + tr(' ratio = change in MPDU count ÷ change in A-MPDU count. Near 1 suggests little batching.',
                 ' 比值 = MPDU 增量 ÷ A-MPDU 增量。接近 1 表示几乎没有多帧聚合。');
  const trials = [];
  for (const name of order) {
    measurements[name][dir].forEach(([mbps,mpdu,ampdu],i) => {
      trials.push('<tr><td>'+label(name)+'</td><td>'+(i+1)+'</td><td>'+mbps.toFixed(3)+
        '</td><td>'+number(mpdu)+'</td><td>'+number(ampdu)+'</td></tr>');
    });
  }
  $('trials').innerHTML = table([tr('Driver','驱动'),tr('Run','轮次'),'Mbps','Δ MPDU','Δ A-MPDU'],trials);
}

function render() {
  document.documentElement.lang = zh ? 'zh-CN' : 'en';
  document.title = tr('Pixel 4 XL · The optional PMF slowdown','Pixel 4 XL · 可选 PMF 与 Wi-Fi 掉速');
  $('lang').textContent = tr('中文','English');
  $('lang').lang = tr('zh-CN','en');
  document.querySelector('.seg').setAttribute('aria-label',tr('Direction','传输方向'));
  for (const [el,en] of languages) el.textContent = zh ? el.dataset.zh : en;
  renderChart();
  const section = [
    ['off',tr('Off','关闭'),'WPA2 · PSK'],
    ['1',tr('Optional','可选'),tr('WPA2/WPA3 · PSK','过渡模式 · PSK')],
    ['required',tr('Required','强制'),'WPA3 · SAE']
  ].map(([id,mode,auth]) => {
    const cell = key => '<td>'+rate(key+'-'+id,'down')+' / '+rate(key+'-'+id,'up')+'</td>';
    return '<tr'+(id==='1'?' class="major"':'')+'><td>'+mode+'<small>'+auth+'</small></td>'+cell('stock')+cell('patched')+'</tr>';
  });
  $('modes').innerHTML = table(['PMF',tr('Stock','原版')+'<br>↓ / ↑ Mbps',tr('Patched','修复版')+'<br>↓ / ↑ Mbps'],section);
  $('old').innerHTML = [tr('Optional','可选'),tr('Off','关闭'),tr('Restored','恢复可选')].map((key,i) =>
    '<div><span>'+key+'</span><b>'+['27.03','216.51','25.50'][i]+'</b><small>Mbps</small></div>').join('');
  $('frames').innerHTML = '<div class="packets"><span>'+tr('Separate','逐次发送')+'</span>' +
    '<i><em></em></i>'.repeat(6)+'</div><div class="packets batch"><span>'+tr('Batched','聚合发送')+
    '</span><i>'+'<em></em>'.repeat(6)+'</i></div><figcaption>'+
    tr('Illustration only. Gray marks overhead per transmission.','原理示意。灰色代表每次发送的固定开销。')+'</figcaption>';
}

$('lang').addEventListener('click', () => {
  zh = !zh;
  render();
  query.searchParams.set('lang',zh ? 'zh' : 'en');
  if (location.protocol.startsWith('http')) history.replaceState(null,'',query);
});
for (const id of ['up','down']) $(id).addEventListener('click', () => {dir=id;renderChart();});
render();

function revealSource() {
  if (location.hash === '#qualcomm') $('qualcomm').open = true;
}
window.addEventListener('hashchange', revealSource);
revealSource();

#!/usr/bin/env python3
"""Render the PMF results and unified diff as static, auditable HTML."""
import argparse
import csv
from decimal import Decimal
from html import escape
from pathlib import Path
from statistics import median

docs = Path(__file__).resolve().parents[1] / 'docs'
patch = docs.parent / 'patches/qcacld-optional-pmf-lineage-23.2-d5e735b3-minimal.diff'
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--check', action='store_true')
args = parser.parse_args()


def write_sections(name, **sections):
    file = docs / name
    old = new = file.read_text()
    for key, text in sections.items():
        start, end = f'<!-- {key}:start -->', f'<!-- {key}:end -->'
        left, rest = new.split(start)
        _, right = rest.split(end)
        new = f'{left}{start}\n{text}\n{end}{right}'
    if old != new:
        if args.check:
            raise SystemExit(f'{name} is stale. Run scripts/build-report-data.py.')
        file.write_text(new)


def results():
    data = {}
    with (docs / 'evidence/pmf-usb-crossover.csv').open(newline='') as f:
        for record in csv.DictReader(f):
            direction = record['direction']
            side = {'down': 'rx', 'up': 'tx'}[direction]
            ratio = Decimal(record[side + '_mpdu']) / Decimal(record[side + '_ampdu'])
            rate = Decimal(record['mbps'])
            assert abs(ratio - Decimal(record[side + '_ratio'])) <= Decimal('0.00051')
            assert abs(int(record['received_bytes']) * 8e-6 / float(record['receiver_s']) - float(rate)) < 0.08
            series = data.setdefault(record['phase'], {}).setdefault(direction, [])
            assert int(record['round']) == len(series) + 1
            series.append((rate, ratio))
    assert set(data) == {d + '-' + k for d in ('stock', 'patched') for k in ('1', '2', 'off', 'required')}
    assert all(len(s[d]) == 3 for s in data.values() for d in ('down', 'up'))

    yield '<table><thead><tr><th scope="col"><span lang="en">Driver</span><span lang="zh-CN">驱动</span></th>'
    yield '<th scope="col">↓ Mbps</th><th scope="col">↑ Mbps</th><th scope="col">RX MPDU/<wbr>A&#8209;MPDU</th></tr></thead>'
    for pair in ('1', '2'):
        yield '<tbody>'
        for key, label, zh in [('stock', 'Stock', '原版'), ('patched', 'Patched', '修复版')]:
            series = data[f'{key}-{pair}']
            down = median(x[0] for x in series['down'])
            up = median(x[0] for x in series['up'])
            ratio = median(x[1] for x in series['down'])
            yield (f'<tr><th scope="row"><span lang="en">{label}</span>'
                   f'<span lang="zh-CN">{zh}</span> {pair}</th>'
                   f'<td><div class="rate"><span class="scale" aria-hidden="true">'
                   f'<i style="width:{down / 8:.2f}%"></i></span><b>{down:.1f}</b></div></td>'
                   f'<td>{up:.1f}</td><td>{ratio:.2f}</td></tr>')
        yield '</tbody>'
    yield '</table>'


def code(lines):
    parts = []
    for line in lines:
        kind = {'+': 'plus', '-': 'minus', '@': 'hunk'}.get(line[:1], 'context')
        parts.append(f'<span class="{kind}">{escape(line)}</span>')
    return '<pre>' + ''.join(parts) + '</pre>'


def files(diff):
    for section in diff.split('diff --git ')[1:]:
        lines = section.splitlines()
        path = lines[0].split()[0].removeprefix('a/')
        name = Path(path).name
        yield f'<section id="{name}"><h2>{escape(path)}</h2>'
        yield code(lines[4:])
        yield '</section>'


diff = patch.read_text()
join = [line[0] + ' ' + line[2:] for line in diff.split('diff --git ')[1].splitlines()
        if line.startswith(('+\t', '-\t'))]
assert len(join) == 3
write_sections('index.html', join=code(join), results='\n'.join(results()))
write_sections('diff.html', patch='\n'.join(files(diff)))

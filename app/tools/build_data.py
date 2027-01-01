"""content/*.txt -> assets/data.js, ref/wbs.json + ref/mean.txt -> assets/wbs.js. Fails on malformed lessons or quiz items."""
import glob, json, os, re
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# ---- WBS rows: [parent, name, unit, WV, WF, Excel row, discipline] flattened; name, unit and discipline are indexes
W = json.load(open(root + '/ref/wbs.json', encoding='utf-8'))
RULES = [[(re.compile(a), b) for a, b in (x.split(' => ') for x in part.split('\n') if ' => ' in x and x[0] != '#')]
         for part in open(root + '/ref/mean.txt', encoding='utf-8').read().split('# headings:')]
leaves = set()       # last-level activities of the contractor files
for s in W[1:]:
    parents = {r['p'] for r in s['r']}
    leaves |= {r['t'] for i, r in enumerate(s['r']) if i not in parents}
mean = lambda t: next((b for a, b in (RULES[0] + RULES[1] if t in leaves else RULES[1] + RULES[0]) if a.search(t.lower())), '')
UNIT = {'no.': 'No', 'no': 'No', 'pcs': 'No', 'm²': 'm2', 'm³': 'm3', 'ml': 'm', 'core': 'Core', 'id': 'Inch-Dia', 'dcm3': 'dm3'}
idx = lambda a, x: a.index(x) if x in a else a.append(x) or len(a) - 1
names, units, discs, out = {}, [], [], []
# contractor sheets have no discipline column: the heading decides, piling also counts inside a Civil heading
DISC = [(re.compile(a), d) for a, d in [
    (r'^(de-?)?mobili[sz]ation', 'Mobilization & Demobilization'), (r'^pre-? ?comm?is', 'Pre-Commissioning'), (r'^comm?isio', 'Assistance in Commissioning'),
    (r'^(piling|pile (driving|fabrication)|pile & piling)$', 'Piling'), (r'^(steel structur(e|al)|structure sts.*)$', 'Steel Structure'),
    (r'^process machinery', 'Process Machinery (Rotary)'), (r'^mechanical|^installation of (tanks|safety)', 'Mechanical (Fix Equipment)'),
    (r'^(sandblastibg & )?paint|^insulation', 'Insulation & Painting'), (r'^piping$|^pipe & fitting', 'Piping'), (r'^electrical', 'Electrical'),
    (r'^instrument(ation)?$', 'Instrument'), (r'^architectural$', 'Architectural'), (r'^hvac$|^testing/adjusting', 'HVAC'), (r'^(civil( works| \(.*\))?|foundation|excavation|pr-\d+)$', 'Civil Works')]]
for s in W:
    for r in s['r']:
        if s['s'] == 'PMS-Overall':
            r['d'] = r['d'].replace(' commissioning', ' Commissioning')
            continue
        d = next((d for a, d in DISC if a.search(r['t'].lower())), '') if r['p'] >= 0 else ''
        r['d'] = s['r'][r['p']]['d'] if r['p'] >= 0 else ''
        if r['p'] >= 0 and s['r'][r['p']]['t'] == 'Receive at Site':
            d = ''      # a purchase list, no discipline
        if d and (not r['d'] or d == 'Piling' and r['d'] == 'Civil Works'):
            r['d'] = d
for s in W:
    flat, parents = [], {r['p'] for r in s['r']}
    for i, r in enumerate(s['r']):
        assert r['p'] < i, (s['s'], r['n'])
        t = r['t'] or r['tag'] or '(بدون نام در فایل)'
        assert i in parents or s['s'] == 'PMS-Overall' or mean(t), f"no meaning in ref/mean.txt: {s['s']}:{r['n']} {t}"
        u = r['u'].lower()
        flat += [r['p'], names.setdefault(t, len(names)), idx(units, UNIT.get(u, u)), float('%.6g' % r['v']), float('%.6g' % r['f']), r['n'], idx(discs, r['d'])]
    out.append(dict(s=s['s'], t=s['t'], swap=int(bool(s['swap'])), r=flat))
means = []
mi = [idx(means, mean(t)) for t in names]
print(sum(len(o['r']) // 7 for o in out), 'WBS rows', len(names), 'names; without meaning:', sum(not means[i] for i in mi))


# ---- tables for section 8, so that no weight is typed by hand
SHEET = {s['s']: s['r'] for s in W}
PMS = SHEET['PMS-Overall']
pc = lambda x: ('%.3g' % (x * 100) if x * 100 < 100 else '%d' % round(x * 100)) + '%'
low = lambda d: d.lower().replace(' ', '')
weight = lambda rows: sum(PMS[i]['f'] for i in rows)
KIDS = {}
for i, r in enumerate(PMS):
    KIDS.setdefault(r['p'], []).append(i)


def groups(d):
    """the groups of a discipline in PMS-Overall over all units: {name: [rows]}"""
    # a row inside another discipline is a slip in the Disc. column (C-4401 B), its weight is already in the row above
    top = [i for i, r in enumerate(PMS) if r['d'] == d and (r['p'] < 0 or PMS[r['p']]['d'] in ('', 'Construction & Installation - Overall'))]
    assert top, d
    g = {}
    for i in top:
        kids = KIDS.get(i, [i])
        if len(kids) == 1 and PMS[kids[0]]['t'].lower() == PMS[i]['t'].lower():
            kids = KIDS.get(kids[0], kids)
        for k in kids:
            t = PMS[k]['t'] or PMS[k]['tag']
            t = SAME.get(t.lower(), t)
            if d != 'Pre-Commissioning' and re.match(r'(SS|BD|CR|RIB)-40|Central Lab|Substation|Sulphur|Unit', t):
                t = 'Unit 40 (ساختمان‌ها)'
            g.setdefault(t, []).append(k)
    return dict(sorted(g.items(), key=lambda x: -weight(x[1])))


def dis(d):
    """@dis Civil Works: its groups with their weights"""
    d = next(r['d'] for r in PMS if low(r['d']) == low(d))
    g = {t: weight(k) for t, k in groups(d).items()}
    tot = sum(g.values())
    big = [(t, f) for t, f in g.items() if f / tot >= .004]
    rest = tot - sum(f for _, f in big)
    return ['| گروه فعالیت | سهم از دیسیپلین | WF (سهم از کل پروژه) |'] + [f'| {k} | {pc(f / tot)} | {pc(f)} |' for k, f in big + ([('بقیه ردیف‌ها', rest)] if rest > 5e-6 else [])] + [f'| **جمع** | 100% | {pc(tot)} |']


SAME = {k: a for a, b in (x.split(' = ') for x in """\
Heat Exchanger = heat exchangers installation
Air Coolers = air cooled heat exchangers (air coolers); air cooled heat exchangers installation (air coolers)
Drums and Drum Internals = drums and drum internals - carbon steel; installation of drums and drum internals
Tanks = installation of tanks; tankage
Safety & Fire Fighting = safety & fire fighting system; installation of safety equipment (incl.extinguishers,eye wash…)
Pumps = installation of pumps
Packages = package; boiler package; chemical injection package; chemical injection packages
Mixer = mixcer; static mixer
Structure Accessories (Ladder, Platform) = structure accessories; structure accessories (ladder , platform & …)
Cable Gland & Termination = cable gland; cable glanding; cable gland & termination kit/splicing kit; termination kit/splicing kit; cable glanding & connection
Tubing = instrument piping & tubing; tubing
Silencer = silencer
Elevator = elevator
Instrument Equipment = instrument equipment installation; instrument
Panel Board & LCS = panel board & ct box
Telecom = telecom cabling; all telecom equipment; telecom cable gland & termination; telecom cable tray and accessories; telecom conduit; telecom junction boxes
Unit 40 (ساختمان‌ها) = electrical; instrumentation; mechanical (fixed equipment)""".split('\n')) for k in b.split('; ')}


def everything():
    """@all: the disciplines of PMS-Overall, heaviest first"""
    kids = {r['p'] for r in PMS}
    g = {}
    for i, r in enumerate(PMS):
        if i not in kids:
            g[r['d']] = g.get(r['d'], 0) + r['f']
    return ['| دیسیپلین | WF (سهم از کل پروژه) |'] + [f'| {d} | {pc(f)} |' for d, f in sorted(g.items(), key=lambda x: -x[1])]


def rec(ref):
    """@rec SOL1:123 : the activities directly under that Excel row"""
    sheet, n = ref.rsplit(':', 1)
    rs = SHEET[sheet]; p = next(i for i, r in enumerate(rs) if r['n'] == int(n))
    kids = [r for r in rs if r['p'] == p]
    assert kids, ref
    un = lambda u: UNIT.get(u.lower(), u.lower())
    return ['| فعالیت | واحد | W.V% |'] + [f"| {r['t']} | {un(r['u']) or '-'} | {pc(r['v'])} |" for r in kids]


open(root + '/assets/wbs.json', 'w', encoding='utf-8').write(json.dumps(
    dict(n=list(names), m=means, mi=mi, u=units, d=discs, g=[[d, [[t, k] for t, k in groups(d).items()]] for d in sorted({r['d'] for r in PMS} - {'', 'Construction & Installation - Overall'}, key=lambda d: -sum(map(weight, groups(d).values())))], w=out), ensure_ascii=False, separators=(',', ':')).replace('.0,', ','))

secs, les = [], []
for f in sorted(glob.glob(root + '/content/*.txt')):
    cur = key = None
    for ln, line in enumerate(open(f, encoding='utf-8').read().split('\n'), 1):
        at = f'{f}:{ln}'
        if line.startswith('## '):
            i, t, sub = line[3:].split(' | '); secs.append(dict(id=i, t=t, sub=sub))
        elif line.startswith('### '):
            i, t = line[4:].split(' | ', 1)
            cur = dict(id=i, sec=secs[-1]['id'], t=t, B=[], c=[], z=[]); les.append(cur); key = None
        elif line.startswith('C: '):
            a, b = line[3:].split(' => '); cur['c'].append([a, b])
        elif line.startswith('T: '):
            q, o, why = line[3:].split(' => ', 2)
            o = [x.strip() for x in o.split(' | ')]
            assert len(o) == 4 and len(set(o)) == 4, at
            cur['z'].append([q, o, why])
        elif re.match(r'[QSEMD]: ', line):
            cur[line[0]] = line[3:]; key = None
        elif line == 'B:': key = 'B'
        elif line.strip():
            assert key == 'B', at + ' stray text'
            cur['B'] += dis(line[5:]) if line.startswith('@dis ') else rec(line[5:]) if line.startswith('@rec ') else everything() if line == '@all' else [line]
for l in les:
    assert all(l.get(k) for k in 'QSEMBcz'), l['id']
assert len({l['id'] for l in les}) == len(les)
assert sum(l['id'][0] == 'q' for l in les) == 27
assert all(low(l['D']) in map(low, discs) for l in les if 'D' in l)
fronts = [c[0] for l in les for c in l['c']]
assert len(set(fronts)) == len(fronts), [x for x in fronts if fronts.count(x) > 1]
os.makedirs(root + '/assets', exist_ok=True)
open(root + '/assets/data.json', 'w', encoding='utf-8').write(
    json.dumps(dict(secs=secs, les=les), ensure_ascii=False, separators=(',', ':')))

z = [q for l in les for q in l['z']]
longest = sum(len(q[1][0]) == max(map(len, q[1])) and sorted(map(len, q[1]))[-1] > sorted(map(len, q[1]))[-2] for q in z)
print(len(les), 'lessons', len(fronts), 'cards', len(z), 'questions; correct is longest in', longest)

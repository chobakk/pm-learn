"""Workbooks -> ref/wbs.json: every WBS row with its W.V% (share of its parent) and W.F% (share of the whole file).
usage: python3 tools/wbs.py DailyReport.xlsm FPS.xlsx IGC.xlsx MSA.xlsx      (pip install python-calamine)"""
import json, os, re, sys
import python_calamine as cal

# sheet: file number, title in the app. swap = the sheet's W.V and W.F headings are the wrong way round
SRC = [
    ('PMS-Overall', 0, 'PMS کل پروژه (PMS-Overall)'),
    ('SOL1', 0, 'Soleh Iran 1: پایپ‌رک، فونداسیون، ساختمان'),
    ('SOL2', 0, 'Soleh Iran 2: Civil و UG'),
    ('Ehds', 0, 'Ehdas: شمع و Civil مخازن'),
    ('FRJP', 0, 'SKF & FRJ: شمع یونیت‌ها'),
    ('PR-5301 FRJ', 0, 'SKF & FRJ: پایپ‌رک 53'),
    ('EXR-Piling', 0, 'Exir: شمع'),
    ('EXR-86&66', 0, 'Exir: پایپ‌رک 66 و 86'),
    ('IGC-PR45', 0, 'IGC: پایپ‌رک 45'),
    ('FPS', 1, 'Fara Petro Sazan: مخازن'),
    ('IGIB', 2, 'IGC: ساختمان‌ها'),
    ('MSA Naphtha', 3, 'Mashin Sazi Arak: دو مخزن نفتا'),
]
num = lambda v: isinstance(v, (int, float)) and not isinstance(v, bool)
txt = lambda v: re.sub(r'\s+', ' ', str(v)).strip()


def rows(d, overall):
    norm = lambda x: re.sub(r'^W\.([VF])%?$', r'W.\1', txt(x))
    h = next(i for i, r in enumerate(d[:15]) if 'W.V' in map(norm, r))
    col = {}
    for j, x in enumerate(d[h]):
        col.setdefault(norm(x), j)
    low = [[txt(x).lower() for x in d[k]] for k in (h, h + 1)]      # some sheets have the id headings one row lower
    pid, own = next(((r.index('sub activity id'), r.index('activity id')) for r in low if 'sub activity id' in r), (8, 9))
    lv, wv, wf, u = col.get('LVL', col.get('LEVEL')), col['W.V'], col['W.F'], col.get('UOM')
    t0, t1 = (col['Activity'], col['Activity'] + 1) if overall else (min(col.get('Task Name', 99), col.get('Activity', 99), col.get('Row', 98) + 1), u or min(wv, wf))
    out = []
    for n, r in enumerate(d[h + 1:], h + 2):
        try:
            level = int(float(r[lv]))
        except (ValueError, TypeError):
            if not (out and num(r[wv]) and r[wv] and txt(r[own])):
                continue
            level = out[-1]['l']      # Ehds row 33 has a weight but no level
        name = [txt(x) for x in r[t0:t1] if isinstance(x, str) and txt(x)]
        if not (num(r[wv]) or num(r[wf])) and not (name and txt(r[own])):
            continue
        out.append(dict(l=level, t=name[-1] if name else '', u=txt(r[u]) if u else '', v=r[wv] if num(r[wv]) else 0, f=r[wf] if num(r[wf]) else 0,
                        n=n, id=txt(r[own]), pid=txt(r[pid]), d=txt(r[col['Disc.']]) if overall else '', tag=txt(r[col['Tag']]) if overall else ''))
    return out


def tree(rs, ids):
    """Parent index per row. ids: from the sheet's parent ids. Otherwise from the levels, where a row without a unit whose
    same-level followers add up to 100% is their heading."""
    depth, at, st = [], {}, []
    for i, r in enumerate(rs):
        head = False
        if not ids and not r['u'] and i + 1 < len(rs) and rs[i + 1]['l'] == r['l'] and rs[i + 1]['u']:
            s, j = 0, i + 1
            while j < len(rs) and rs[j]['l'] == r['l'] and rs[j]['u']:
                s += rs[j]['v']; j += 1
            head = abs(s - 1) < .02 or (s == 0 and r['v'] == 0)
        depth.append(r['l'] * 2 - head)
        while st and depth[st[-1]] >= depth[i]:
            st.pop()
        up = st[-1] if st else -1
        r['p'] = at.get(r['pid'], up) if ids else up
        st.append(i)
        if r['id']:
            at[r['id']] = i


def regroup(rs):
    """SOL2 goes on after its Contingences rows with items that were added later: their ids tell where they belong."""
    at = {r['id']: i for i, r in enumerate(rs) if r['id']}
    for r in rs[next(i for i, r in enumerate(rs) if r['t'] == 'Contingences') + 3:]:
        home = r['id'].rsplit('.', 1)[0]
        if r['l'] == 7 and home[-3:] == '.CV' or not r['id'] and r['l'] == 4:
            r['p'] = at.get(home, at['SI2.CI'])


def check(rs):
    """(rows whose children's WV do not add up to 100%, parents checked)"""
    kids = {}
    for r in rs:
        kids.setdefault(r['p'], []).append(r)
    bad = [(rs[p]['n'], rs[p]['t'][:40], round(sum(x['v'] for x in k), 3), len(k)) for p, k in kids.items() if p >= 0 and abs(sum(x['v'] for x in k) - 1) > .005]
    return bad, len(kids) - 1


def main(files):
    books = [cal.CalamineWorkbook.from_path(f) for f in files]
    res = []
    for sheet, b, title in SRC:
        rs = rows(books[b].get_sheet_by_name(sheet).to_python(skip_empty_area=False), sheet == 'PMS-Overall')
        best = None
        for swap in (False, True):
            for ids in (False, True):
                t = [dict(r, v=r['f'], f=r['v']) if swap else dict(r) for r in rs]
                tree(t, ids)
                bad, n = check(t)
                k = sum(b[2] != 0 for b in bad)     # a parent whose children all have weight 0 is not used in this sheet
                if best is None or (k, len(bad)) < best[0]:
                    best = (k, len(bad)), swap, ids, t, bad, n
        _, swap, ids, rs, bad, n = best
        if sheet == 'SOL2':
            regroup(rs)
            bad, n = check(rs)
        print(f'{sheet:13}{len(rs):6} rows  {n:5} parents  {len(bad):3} not 100%{"  headings swapped" if swap else ""}{"  by id" if ids else ""}', [b for b in bad if b[2]])
        res.append(dict(s=sheet, t=title, swap=swap, r=rs))
    json.dump(res, open(os.path.dirname(os.path.abspath(__file__)) + '/../ref/wbs.json', 'w', encoding='utf-8'), ensure_ascii=False)


if __name__ == '__main__':
    main(sys.argv[1:])

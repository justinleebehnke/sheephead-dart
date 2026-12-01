import csv, glob, re, sys, collections

rows = []
DIR = sys.argv[2] if len(sys.argv) > 2 else '.'
for f in sorted(glob.glob(DIR + '/dis_*.tsv')):
    with open(f) as fh:
        rows += list(csv.DictReader(fh, delimiter='\t'))
decisions = 0
for f in glob.glob(DIR + '/dis_*.log'):
    m = re.search(r'decisions (\d+)', open(f).read().strip().splitlines()[-1])
    if m: decisions += int(m.group(1))

# v6's deciding principle, named by its explanation's opening words.
PRINCIPLES = [
    ('As picker, lead trump', 'PickerLeadsHighTrump'),
    ('highest trump still', 'PickerCashesBoss'),
    ('is still out, so leading it', 'PickerLeadsJack'),
    ('Trump in yourself', 'TrumpInForFriend'),
    ('give the other side as few points', 'ShedFewestTrumpPoints'),
    ('A friend threw off', 'LeadFriendsThrow'),
    ('Trump high enough', 'DefenderTrumpsHigh'),
    ('stopper', 'ThrowCheapest(stopper)'),
    ('only card', 'OnlyCard'), ('Leaster', 'LeasterPlay'),
    ('boss', 'PickerCashesBoss'), ('Lead your highest trump', 'PickerLeadsHighTrump'),
    ('pull trump', 'PickerLeadsHighTrump'), ('As the partner', 'PartnerLeadsTrump'),
    ('ace', 'LeadFailAce'), ('On defense, lead fail', 'DefenderLeadsFail'),
    ('lead trump', 'DefenderLeadsTrump'), ('Lead your cheapest', 'LeadCheapest'),
    ('schmear', 'SafeSchmear'), ('Schmear', 'SafeSchmear'),
    ('cover', 'CoverFriend'), ('Cover', 'CoverFriend'),
    ('friend', 'GiveLittleToFriend'), ('cheapest card that beats', 'WinCheaply'),
    ('Keep your high trump', 'KeepHighTrump'), ('Give them nothing', 'ThrowCheapest'),
    ('cheapest', 'ThrowCheapest'),
]
def principle(reason):
    for key, name in PRINCIPLES:
        if key in reason: return name
    return 'other:' + ' '.join(reason.split()[:6])

def change(r):
    if r['v6kind'] != r['netkind']:
        return f"{r['v6kind']}->{r['netkind']}"
    if r['netHigher'] != '-':
        return f"trump {r['netHigher']}"
    d = int(r['netpts']) - int(r['v6pts'])
    return 'fail more pts' if d > 0 else 'fail fewer pts' if d < 0 else 'fail same pts'

groups = collections.defaultdict(list)
for r in rows:
    key = (principle(r['reason']), r['role'], r['lead'], 'pos' + r['pos'], change(r))
    groups[key].append(float(r['gain']))

total = sum(float(r['gain']) for r in rows)
print(f'decisions {decisions}  disagreements {len(rows)} ({100*len(rows)/decisions:.1f}%)')
print(f'look-ahead gain from following the net: {1000*total/decisions:+.1f} per 1000 decisions\n')
print(f"{'principle':22}{'role':9}{'lead':7}{'pos':5}{'net change':17}{'n':>6}{'mean':>7}{'win%':>6}{'per1k':>7}")
ranked = sorted(groups.items(), key=lambda kv: -sum(kv[1]))
for (p, role, lead, pos, ch), g in ranked[:int(sys.argv[1]) if len(sys.argv) > 1 else 30]:
    wins = sum(1 for x in g if x > 0) / len(g)
    print(f'{p:22}{role:9}{lead:7}{pos:5}{ch:17}{len(g):6}{sum(g)/len(g):7.2f}{100*wins:6.0f}{1000*sum(g)/decisions:7.2f}')

print('\nBy v6 principle overridden:')
byp = collections.defaultdict(list)
for r in rows: byp[principle(r['reason'])].append(float(r['gain']))
for p, g in sorted(byp.items(), key=lambda kv: -sum(kv[1])):
    print(f'  {p:24}{len(g):6}  mean {sum(g)/len(g):+.2f}  per1k {1000*sum(g)/decisions:+.2f}')

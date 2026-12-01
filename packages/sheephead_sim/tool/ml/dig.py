import csv, glob, collections, sys
rows=[]
for f in glob.glob('d2/dis_*.tsv'):
    rows += list(csv.DictReader(open(f), delimiter='\t'))
def show(title, sel, keyf, top=12):
    g=collections.defaultdict(list)
    for r in rows:
        if sel(r): g[keyf(r)].append(float(r['gain']))
    print('\n==', title, sum(len(v) for v in g.values()))
    for k,v in sorted(g.items(), key=lambda kv:-sum(kv[1]))[:top]:
        print(f'  {str(k):60} n={len(v):5} mean={sum(v)/len(v):+.2f} win={100*sum(x>0 for x in v)/len(v):3.0f}%')
P1=lambda r: r['role']=='picker' and r['lead']=='lead' and r['v6kind']=='trump' and r['netkind']=='trump'
show('P1 picker lead: v6 card -> net card', P1, lambda r:(r['v6card'], r['netcard']))
show('P1 by is v6 card the boss trump', P1, lambda r:('v6=boss' if r['v6card']==r['bossTrump'] else 'v6 not boss', 'net=boss' if r['netcard']==r['bossTrump'] else 'net not boss'))
show('P1 by partner revealed / trick no', P1, lambda r:(r['revealed'], r['trickNo']))
show('P1 by my trump count / trump out', P1, lambda r:(r['myTrump'], r['outTrump']))

ORDER='Q♣ 7♦ Q♠ Q♥ Q♦ J♣ J♠ J♥ J♦ A♦ 10♦ K♦ 9♦ 8♦'.split()
def trumps(hand): return [c for c in hand.split() if c in ORDER]
def rel(r):
    t=sorted(trumps(r['hand']), key=ORDER.index)
    n=r['netcard']
    tag='lowest' if n==t[-1] else 'highest' if n==t[0] else 'middle'
    kind='queen/7' if n in ORDER[:5] else 'jack' if n.startswith('J') else 'low diamond'
    return (tag, kind)
if len(sys.argv)>1 and sys.argv[1]=='p1':
    show('P1 (v6 not boss): which trump the net leads', lambda r: P1(r) and r['v6card']!=r['bossTrump'], rel)
    show('P1 (v6 not boss): do I hold a jack at all', lambda r: P1(r) and r['v6card']!=r['bossTrump'],
         lambda r:('has jack' if any(c.startswith('J') for c in trumps(r['hand'])) else 'no jack', rel(r)[1]))
if len(sys.argv)>1 and sys.argv[1]=='p2':
    P2=lambda r: r['role']=='defender' and r['lead']=='follow' and r['v6kind']=='fail' and r['netkind']=='trump' and r['ledKind'] not in ('trump','-')
    show('P2 by friend winning / unbeatable / players after', P2, lambda r:(r['winFriend'], r['unbeatable'], 'after='+r['after']))
    show('P2 by winning card kind', P2, lambda r:('winning trump' if r['winningCard'] in ORDER else 'winning fail '+r['winningCard'][:-1], 'pos'+r['pos']))
    show('P2 by net card / net wins now', P2, lambda r:(r['netcard'] if r['netcard'] in ORDER[:5] else 'jack' if r['netcard'].startswith('J') else 'low dia', r['netWinsNow']))
    show('P2 picker after me?', P2, lambda r:(r['pickerLast'], r['revealed'], 'after='+r['after']))
if len(sys.argv)>1 and sys.argv[1]=='p3':
    P3=lambda r: r['role']=='defender' and r['lead']=='follow' and r['ledKind']=='trump' and r['netHigher']=='higher' and 'must follow trump' in r['reason']
    show('P3 net wins now / v6 wins now', P3, lambda r:('net wins' if r['netWinsNow']=='true' else 'net loses', 'v6 wins' if r['v6WinsNow']=='true' else 'v6 loses'))
    show('P3 friend winning / after', P3, lambda r:('friend winning' if r['winFriend']=='true' else 'enemy winning', 'after='+r['after']))
    show('P3 net card points / v6 card points', P3, lambda r:('net '+r['netpts'], 'v6 '+r['v6pts']))
    show('P3 trick points', P3, lambda r: min(int(r['trickPts'])//5*5, 20))
    print([r['reason'][:150] for r in rows if P3(r)][:2])
if len(sys.argv)>1 and sys.argv[1]=='p4':
    P4=lambda r: r['role']=='picker' and r['lead']=='follow' and 'cheapest card that beats' in r['reason'] and r['netkind']=='trump' and r['v6kind']=='trump'
    show('P4 pos / after / higher?', P4, lambda r:('pos'+r['pos'], 'after='+r['after'], r['netHigher']))
    show('P4 net card vs boss', P4, lambda r:('net=boss' if r['netcard']==r['bossTrump'] else 'net not boss', 'led '+r['ledKind']))
    show('P4 v6 -> net', P4, lambda r:(r['v6card'], r['netcard']), 14)
    show('P4 revealed/partner', P4, lambda r:(r['revealed'], r['trickNo']))

# Teste E2E do frontend com o Supabase simulado (a rede do ambiente de testes não chega ao supabase.co).
# Verifica que a app chama a API com os dados certos: auth, perfil, modalidades, plano,
# conclusões, corridas (+GPS +splits), chat, ranking, offline/sincronização, sessão e logout.
import os, sys, json, time, uuid, base64, re
from urllib.parse import urlparse, parse_qs
from playwright.sync_api import sync_playwright

URL = sys.argv[1]
BASE = os.environ.get('EXPO_PUBLIC_SUPABASE_URL', 'https://ppkozsmksjejvprtsyfu.supabase.co')
data = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'plan_data.json')))
UID = str(uuid.uuid4())
SPORTS = [{'id': i + 1, 'slug': s.lower(), 'name': s, 'created_at': '2026-11-29T00:00:00Z'} for i, s in enumerate(['Corrida', 'Basquetebol', 'Futebol', 'Voleibol'])]
DB = {'profile': {'id': UID, 'display_name': 'Rita', 'age': None, 'weight_kg': None, 'height_cm': None, 'avatar_path': None, 'onboarded': False, 'show_in_ranking': True},
      'prefs': {'user_id': UID, 'level': 1, 'equipment': 0, 'goal': None, 'days_per_week': 4, 'session_minutes': 60, 'limitations': []},
      'user_sports': [], 'improvements': [], 'plan': None, 'completions': [], 'runs': [], 'points': [], 'splits': [], 'convs': [], 'msgs': [],
      'calls': [], 'offline': False, 'logout': 0, 'recover': 0}

def make_plan():
    tdes = []
    pos = 0
    for c in data['RUNNING_D']:
        for it in c['it']:
            tdes.append({'id': str(uuid.uuid4()), 'position': pos, 'prescription': it[1], 'attribute_tag': it[2] if len(it) > 2 and it[2] else None,
                         'exercises': {'name': it[0], 'protects_tendon': bool(it[3]) if len(it) > 3 else False,
                                       'training_categories': {'name': c['n'], 'color_token': c['c'], 'attribute': c['g']}}})
            pos += 1
    days = [{'id': str(uuid.uuid4()), 'position': i, 'day_label': d[0], 'day_name': d[1], 'title': d[2], 'is_rest': len(d) > 3 and d[3] == -1,
             'planned_tasks': d[3] if len(d) > 3 and d[3] != -1 else None, 'training_day_exercises': tdes if i == 0 else []} for i, d in enumerate(data['RUNNING_DAYS'])]
    return {'id': str(uuid.uuid4()), 'sport_id': 1, 'title': 'Plano de corrida · Ritmo e resistência', 'weeks': 8, 'sports': {'name': 'Corrida'}, 'training_days': days}

def jwt():
    b = lambda o: base64.urlsafe_b64encode(json.dumps(o).encode()).rstrip(b'=').decode()
    return f"{b({'alg':'HS256','typ':'JWT'})}.{b({'sub':UID,'role':'authenticated','aud':'authenticated','exp':int(time.time())+3600,'email':'rita@fitplan.test'})}.sig"

USER = {'id': UID, 'aud': 'authenticated', 'role': 'authenticated', 'email': 'rita@fitplan.test', 'app_metadata': {}, 'user_metadata': {'display_name': 'Rita'}, 'created_at': '2026-11-29T00:00:00Z'}
def session():
    return {'access_token': jwt(), 'token_type': 'bearer', 'expires_in': 3600, 'expires_at': int(time.time()) + 3600, 'refresh_token': 'r1', 'user': USER}

def score():
    real = [r for r in DB['runs'] if not r['is_simulated']]
    pts = 5 * len(DB['completions']) + sum(int(float(r['distance_m']) // 1000) * 10 for r in real)
    return {'user_id': UID, 'total_points': pts, 'completed_exercises': len(DB['completions']), 'real_runs': len(real), 'real_distance_m': 0,
            'current_streak_days': 1 if pts else 0, 'last_activity_on': None, 'updated_at': '2026-11-29T00:00:00Z'}

def handler(route, request):
    u = urlparse(request.url); path = u.path; q = parse_qs(u.query); m = request.method
    body = None
    try: body = request.post_data_json
    except Exception: body = None
    accept_obj = 'vnd.pgrst.object' in (request.headers.get('accept') or '')
    def ok(payload=None, status=200):
        if payload is None: return route.fulfill(status=204 if status == 200 else status, body='')
        if accept_obj and isinstance(payload, list):
            if not payload: return route.fulfill(status=406, content_type='application/json', body=json.dumps({'code': 'PGRST116', 'message': 'no rows'}))
            payload = payload[0]
        return route.fulfill(status=status, content_type='application/json', body=json.dumps(payload))
    if m == 'OPTIONS': return route.fulfill(status=200, headers={'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*'})
    if DB['offline'] and '/rest/' in path: return route.abort('internetdisconnected')
    DB['calls'].append(f"{m} {path}")
    if path == '/auth/v1/token': return ok(session())
    if path == '/auth/v1/user': return ok(USER)
    if path == '/auth/v1/logout': DB['logout'] += 1; return ok(None)
    if path == '/auth/v1/recover': DB['recover'] += 1; return ok({})
    t = path.replace('/rest/v1/', '')
    eqv = lambda k: (q.get(k, [''])[0]).replace('eq.', '')
    if t == 'profiles':
        if m == 'PATCH': DB['profile'].update(body); return ok(None)
        return ok([DB['profile']])
    if t == 'training_preferences':
        if m == 'PATCH': DB['prefs'].update(body); return ok(None)
        return ok([DB['prefs']])
    if t == 'sports': return ok(SPORTS)
    if t == 'user_sports':
        if m == 'DELETE': DB['user_sports'] = []; DB['improvements'] = []; return ok(None)
        if m == 'POST': DB['user_sports'] += body; return ok(None, 201)
        return ok([dict(r, created_at='2026-11-29T00:00:00Z') for r in DB['user_sports']])
    if t == 'user_improvements':
        if m == 'POST': DB['improvements'] += body; return ok(None, 201)
        return ok(DB['improvements'])
    if t == 'rpc/create_plan_from_template':
        DB['plan'] = make_plan(); DB['plan_sport_arg'] = body; return ok(DB['plan']['id'])
    if t == 'training_plans': return ok([DB['plan']] if DB['plan'] else [])
    if t == 'training_completions':
        if m == 'POST':
            rows = body if isinstance(body, list) else [body]
            for r in rows:
                if not any(c['day_exercise_id'] == r['day_exercise_id'] and c['week_number'] == r['week_number'] for c in DB['completions']): DB['completions'].append(r)
            return ok(None, 201)
        if m == 'DELETE':
            DB['completions'] = [c for c in DB['completions'] if not (c['day_exercise_id'] == eqv('day_exercise_id') and str(c['week_number']) == eqv('week_number'))]
            return ok(None)
        return ok(DB['completions'])
    if t == 'runs':
        if m == 'POST':
            rows = body if isinstance(body, list) else [body]
            for r in rows:
                if not any(x['id'] == r['id'] for x in DB['runs']): DB['runs'].append(r)
            return ok(None, 201)
        return ok([dict(r, run_splits=[s for s in DB['splits'] if s['run_id'] == r['id']]) for r in DB['runs']])
    if t == 'run_points': DB['points'] += body; return ok(None, 201)
    if t == 'run_splits': DB['splits'] += body; return ok(None, 201)
    if t == 'chat_conversations':
        if m == 'POST':
            c = {'id': str(uuid.uuid4())}; DB['convs'].append(c); return ok([c], 201)
        return ok(DB['convs'])
    if t == 'chat_messages':
        if m == 'POST': DB['msgs'] += (body if isinstance(body, list) else [body]); return ok(None, 201)
        return ok([])
    if t == 'user_scores': return ok([score()])
    if t == 'rpc/get_leaderboard':
        return ok([{'rank': 1, 'display_name': DB['profile']['display_name'], 'total_points': score()['total_points'], 'current_streak_days': 1, 'is_me': True},
                   {'rank': 2, 'display_name': 'Outro Utilizador', 'total_points': 0, 'current_streak_days': 0, 'is_me': False}])
    print('UNMOCKED', m, path); return route.fulfill(status=404, body='{}')

res = []
def check(name, cond, detail=''):
    res.append(bool(cond)); print(('PASS' if cond else 'FAIL'), name, ('· ' + str(detail)) if detail != '' else '')

with sync_playwright() as p:
    b = p.chromium.launch(args=['--no-sandbox'])
    ctx = b.new_context(viewport={'width': 400, 'height': 860}, geolocation={'latitude': 41.15, 'longitude': -8.61}, permissions=['geolocation'])
    ctx.route(BASE + '/**', handler)
    pg = ctx.new_page(); errors = []
    pg.on('pageerror', lambda e: errors.append(str(e)[:120]))
    pg.goto(URL); pg.wait_for_timeout(2500)
    nav = lambda label: pg.locator('nav button', has_text=label).click()

    check('1. ecrã de login aparece sem sessão', pg.get_by_text('Entrar na tua conta').count() > 0)
    pg.fill('#au-em', 'nao-e-email'); pg.fill('#au-pw', '123456'); pg.get_by_role('button', name='Entrar', exact=True).click(); pg.wait_for_timeout(200)
    check('   validação de email', pg.get_by_text('Escreve um email válido').count() > 0)
    pg.get_by_text('Ainda não tens conta?').click()
    check('   ecrã de registo', pg.locator('#au-nm').count() == 1)
    pg.get_by_text('Voltar ao início de sessão').click(); pg.get_by_text('Esqueceste a palavra-passe?').click()
    pg.fill('#au-em', 'rita@fitplan.test'); pg.get_by_role('button', name='Enviar ligação').click(); pg.wait_for_timeout(600)
    check('   recuperação de palavra-passe chama /auth/v1/recover', DB['recover'] == 1 and pg.get_by_text('vais receber uma ligação').count() > 0)
    pg.get_by_text('Voltar ao início de sessão').click()
    pg.fill('#au-em', 'rita@fitplan.test'); pg.fill('#au-pw', 'segredo123'); pg.get_by_role('button', name='Entrar', exact=True).click(); pg.wait_for_timeout(2500)
    check('2. login → onboarding com nome do registo', pg.get_by_text('Vamos criar o teu plano').count() > 0 and pg.input_value('#ob-nm') == 'Rita', pg.input_value('#ob-nm') if pg.locator('#ob-nm').count() else '')

    pg.fill('#ob-age', '22'); pg.fill('#ob-w', '60'); pg.fill('#ob-h', '168')
    pg.get_by_role('button', name='Continuar').click(); pg.get_by_role('button', name='Corrida').click(); pg.get_by_role('button', name='Basquetebol').click()
    pg.get_by_role('button', name='Continuar').click()
    pg.get_by_role('button', name='Resistência').first.click(); pg.get_by_role('button', name='Cadência').first.click(); pg.get_by_role('button', name='Drible').click()
    pg.get_by_role('button', name='Continuar').click(); pg.get_by_role('button', name='Avançado').click(); pg.get_by_role('button', name='Continuar').click()
    pg.get_by_role('button', name='Continuar').click(); pg.get_by_role('button', name='Joelho').click()
    pg.get_by_role('button', name='Criar plano').click(); pg.wait_for_timeout(3000)
    pr = DB['profile']; pf = DB['prefs']
    check('3. perfil gravado', pr['onboarded'] and pr['age'] == 22 and float(pr['weight_kg']) == 60 and pr['height_cm'] == 168, {k: pr[k] for k in ['onboarded', 'age', 'weight_kg', 'height_cm']})
    check('4. preferências gravadas', pf['level'] == 2 and pf['limitations'] == ['Joelho'], {k: pf[k] for k in ['level', 'equipment', 'limitations', 'days_per_week']})
    check('   modalidades (Corrida principal + Basquetebol)', sorted((r['sport_id'], r['is_primary']) for r in DB['user_sports']) == [(1, True), (2, False)], DB['user_sports'])
    check('   áreas a melhorar', len(DB['improvements']) == 3, [i['area'] for i in DB['improvements']])
    check('5. plano criado no servidor (RPC)', DB['plan'] is not None and DB.get('plan_sport_arg') == {'p_sport_id': 1}, DB.get('plan_sport_arg'))
    check('   ecrã do plano carregado', pg.get_by_text('Olá, Rita').count() > 0)

    pg.get_by_role('button', name='Exercícios').click(); pg.wait_for_timeout(300)
    pg.locator('button.it').nth(1).click(); pg.wait_for_timeout(1500)
    first_ids = [t['id'] for t in DB['plan']['training_days'][0]['training_day_exercises']]
    check('6. exercício concluído enviado (id certo, semana 1)', len(DB['completions']) == 1 and DB['completions'][0]['day_exercise_id'] == first_ids[1] and DB['completions'][0]['week_number'] == 1, DB['completions'])
    pg.locator('button.back').first.click()
    pg.locator('.weeks button', has_text='S2').click(); pg.wait_for_timeout(200)
    pg.get_by_role('button', name='Exercícios').click(); pg.wait_for_timeout(200)
    check('   semana 2 começa vazia (progresso por semana)', pg.locator('button.it.on').count() == 0)
    pg.locator('button.back').first.click(); pg.locator('.weeks button', has_text='S1').click()

    nav('Gravar'); pg.wait_for_timeout(300)
    pg.get_by_role('button', name='INICIAR SIMULAÇÃO').click(); pg.wait_for_timeout(3300)
    pg.get_by_role('button', name='PAUSAR CORRIDA').click(); pg.get_by_role('button', name='CONCLUIR').click()
    pg.get_by_role('button', name='Guardar corrida 🏃').click(); pg.wait_for_timeout(1500)
    sim = [r for r in DB['runs'] if r['is_simulated']]
    check('7. corrida simulada gravada e marcada', len(sim) == 1 and sim[0]['moving_seconds'] >= 3, sim[0] if sim else None)

    # corrida com GPS real (geolocalização simulada pelo browser): ~1,25 km para norte
    pg.locator('.pill', has_text='Demo').click(); pg.wait_for_timeout(200)
    pg.get_by_role('button', name='INICIAR CORRIDA').click(); pg.wait_for_timeout(1200)
    lat = 41.15
    for i in range(26):
        lat += 0.00045  # ≈50 m
        ctx.set_geolocation({'latitude': lat, 'longitude': -8.61, 'accuracy': 5})
        pg.wait_for_timeout(350)
    hud = pg.inner_text('main')
    pg.get_by_role('button', name='PAUSAR CORRIDA').click(); pg.get_by_role('button', name='CONCLUIR').click(); pg.wait_for_timeout(300)
    check('   resumo mostra percurso real', pg.locator('svg polyline').count() >= 1 and pg.get_by_text('Percurso ilustrativo').count() == 0)
    pg.fill('input >> nth=0', 'Corrida no parque')
    pg.get_by_role('button', name='Guardar corrida 🏃').click(); pg.wait_for_timeout(2000)
    real = [r for r in DB['runs'] if not r['is_simulated']]
    rid = real[0]['id'] if real else None
    pts = [x for x in DB['points'] if x['run_id'] == rid]; spl = [x for x in DB['splits'] if x['run_id'] == rid]
    check('8. corrida GPS real gravada', len(real) == 1 and real[0]['title'] == 'Corrida no parque' and float(real[0]['distance_m']) > 1100, real[0] if real else None)
    check('9. pontos GPS enviados', len(pts) >= 20 and all(-90 <= x['latitude'] <= 90 for x in pts) and [x['seq'] for x in pts] == list(range(len(pts))), f'{len(pts)} pontos')
    check('   split do km 1 enviado', len(spl) == 1 and spl[0]['km'] == 1, spl)
    check('10. histórico mostra GPS e Demo', pg.get_by_text('📍 GPS').count() >= 1 and pg.get_by_text('⚡ Demo').count() >= 1)

    nav('Coach'); pg.wait_for_timeout(200); pg.get_by_role('button', name='Como aquecer?').click(); pg.wait_for_timeout(1500)
    check('    conversa do coach gravada', len(DB['convs']) == 1 and [m_['role'] for m_ in DB['msgs']] == ['user', 'coach'], [m_['role'] for m_ in DB['msgs']])

    nav('Rank'); pg.wait_for_timeout(300)
    body = pg.inner_text('main')
    check('    ranking vem do servidor (get_leaderboard)', 'Outro Utilizador' in body and 'Rita (tu)' in body and 'Skywalker' not in body)

    # offline → fila → sincronizar
    DB['offline'] = True
    nav('Plano'); pg.wait_for_timeout(200); pg.get_by_role('button', name='Exercícios').click(); pg.wait_for_timeout(200)
    pg.locator('button.it').nth(2).click(); pg.wait_for_timeout(1500)
    nav('Ajustes'); pg.wait_for_timeout(300)
    check('    offline: alteração fica por sincronizar', pg.get_by_text('por sincronizar').count() > 0 and len(DB['completions']) == 1)
    DB['offline'] = False
    pg.get_by_role('button', name='Sincronizar agora').click(); pg.wait_for_timeout(2000)
    check('    ligação volta: fila enviada', len(DB['completions']) == 2 and pg.get_by_text('tudo sincronizado').count() > 0, len(DB['completions']))

    pg.reload(); pg.wait_for_timeout(3500)
    check('11. sessão persiste após recarregar', pg.get_by_text('Entrar na tua conta').count() == 0 and pg.get_by_text('Olá, Rita').count() > 0)
    pg.get_by_role('button', name='Exercícios').click(); pg.wait_for_timeout(300)
    check('    progresso reidratado do servidor', pg.locator('button.it.on').count() == 2)
    nav('Gravar'); pg.wait_for_timeout(300)
    check('    histórico reidratado do servidor', pg.get_by_text('Corrida no parque').count() == 1)
    pg.screenshot(path='/tmp/cloud_runs.png')

    nav('Ajustes'); pg.wait_for_timeout(300)
    check('    email da sessão visível', pg.get_by_text('rita@fitplan.test').count() > 0)
    pg.screenshot(path='/tmp/cloud_settings.png', full_page=True)
    pg.get_by_role('button', name='Terminar sessão').click(); pg.wait_for_timeout(1500)
    keys = pg.evaluate("Object.keys(localStorage)")
    check('12. logout → login + cache limpa', DB['logout'] == 1 and pg.get_by_text('Entrar na tua conta').count() > 0 and not [k for k in keys if k.startswith('ft_') and k != 'ft_outbox_v1'], keys)
    pg.screenshot(path='/tmp/cloud_login.png')
    check('13. sem erros JS (exceto hidratação SSR já existente)', not [e for e in errors if '#418' not in e], errors)
    b.close()
print('RESULT', sum(res), '/', len(res))

import os, sys, time
from playwright.sync_api import sync_playwright
URL = sys.argv[1]
errors = []
res = []
def check(name, cond, detail=''):
    res.append((name, bool(cond), detail)); print(('PASS' if cond else 'FAIL'), name, detail)
with sync_playwright() as p:
    b = p.chromium.launch(args=['--no-sandbox'])
    ctx = b.new_context(viewport={'width': 400, 'height': 860})
    pg = ctx.new_page()
    pg.on('pageerror', lambda e: errors.append(str(e)))
    pg.goto(URL); pg.wait_for_timeout(2500)
    check('abre onboarding em modo local', pg.get_by_text('Vamos criar o teu plano').count() > 0)
    pg.fill('#ob-nm', 'Rita'); pg.fill('#ob-age', '22'); pg.fill('#ob-w', '60'); pg.fill('#ob-h', '168')
    pg.get_by_role('button', name='Continuar').click()
    pg.get_by_role('button', name='Corrida').click()
    pg.get_by_role('button', name='Continuar').click()
    pg.get_by_role('button', name='Resistência').first.click()
    for _ in range(3): pg.get_by_role('button', name='Continuar').click()
    pg.get_by_role('button', name='Criar plano').click(); pg.wait_for_timeout(800)
    check('plano criado', pg.get_by_text('Olá, Rita').count() > 0)
    check('sequência real (0 dias)', pg.get_by_text('0 dias').count() > 0)
    pg.get_by_role('button', name='Exercícios').click(); pg.wait_for_timeout(300)
    pg.locator('button.it').first.click(); pg.wait_for_timeout(300)
    check('exercício marcado', pg.locator('button.it.on').count() == 1)
    pg.locator('button.back').first.click()
    # gravar corrida simulada
    pg.locator('nav button', has_text='Gravar').click(); pg.wait_for_timeout(300)
    check('histórico vazio (sem corrida falsa)', pg.get_by_text('Ainda não gravaste nenhuma corrida').count() > 0)
    pg.get_by_role('button', name='INICIAR SIMULAÇÃO').click(); pg.wait_for_timeout(4200)
    pg.get_by_role('button', name='PAUSAR CORRIDA').click()
    pg.get_by_role('button', name='CONCLUIR').click(); pg.wait_for_timeout(300)
    check('aviso corrida simulada', pg.get_by_text('Corrida simulada (modo Demo)').count() > 0)
    check('sem banner de recorde falso', pg.get_by_text('Recorde Pessoal').count() == 0)
    pg.get_by_role('button', name='Guardar corrida 🏃').click(); pg.wait_for_timeout(500)
    check('corrida no histórico marcada Demo', pg.get_by_text('⚡ Demo').count() > 0)
    ls = pg.evaluate("JSON.parse(localStorage.getItem('ft_runs_v2')||'[]')")
    check('corrida guardada localmente', len(ls) == 1 and ls[0]['isSimulated'] and ls[0]['movingSec'] >= 3, f"{len(ls)} corrida(s), {ls[0]['distanceM'] if ls else 0} m")
    # ranking
    pg.locator('nav button', has_text='Rank').click(); pg.wait_for_timeout(300)
    body = pg.inner_text('main')
    check('liga sem atletas fictícios', 'Skywalker' not in body and 'Marathon' not in body and 'Rita (tu)' in body)
    # coach
    pg.locator('nav button', has_text='Coach').click(); pg.wait_for_timeout(300)
    pg.get_by_role('button', name='Como aquecer?').click(); pg.wait_for_timeout(900)
    check('coach responde', pg.locator('.m.c').count() >= 2)
    # ajustes
    pg.locator('nav button', has_text='Ajustes').click(); pg.wait_for_timeout(300)
    check('aviso modo local', pg.get_by_text('Modo local').count() > 0)
    # persistência após recarregar
    pg.reload(); pg.wait_for_timeout(2500)
    check('dados persistem após recarregar', pg.get_by_text('Olá, Rita').count() > 0)
    pg.screenshot(path='/tmp/local_plan.png')
    check('sem erros JS', not errors, '; '.join(errors)[:300])
    b.close()
print('RESULT', sum(r[1] for r in res), '/', len(res))

"""Tira prints das telas na versão web, no tamanho do celular (360x760, 2x).

Só para conferir o visual: roda depois que o APK já foi publicado e não impede
nada. Uso: python3 tool/prints.py PASTA_DO_SITE PASTA_DOS_PRINTS
"""
import functools
import http.server
import os
import sys
import threading

from playwright.sync_api import sync_playwright

ESCURO, CLARO = "", "&tema=minimal-claro"

# nome, endereço (depois de ?demo=1) e quanto rolar antes de cada print
TELAS = [
    ("inicio", ESCURO, (0, 760, 1520, 2280, 4300)),
    ("inicio-valor-no-fundo", "&conta=fundo", (0,)),
    ("inicio-valor-em-cima", "&conta=cima", (0,)),
    ("extrato", "&aba=1", (0, 700)),
    ("analise", "&aba=1&analise=1", (0, 700, 1400, 6500)),
    ("planejar", "&aba=2", (0, 700, 8300)),
    ("investimentos", "&aba=3", (0, 700, 1400)),
    ("investimentos-valor-em-cima", "&aba=3&valor=cima", (0,)),
    ("menu", "&tela=menu", (0,)),
    ("lancar", "&tela=lancar", (0,)),
    ("valores", "&tela=valores", (0, 700)),
    ("limites", "&tela=limites", (0, 2300)),
    ("cartao", "&tela=cartao", (0,)),
    ("ativo", "&tela=ativo", (0, 700)),
    ("documentos", "&tela=docs", (0,)),
    ("notas", "&tela=notas", (0,)),
    ("marcos", "&tela=marcos", (0, 700)),
    ("festa", "&tela=marco-festa&marco=4", (0,)),
    ("ajustes", "&tela=ajustes", (0, 700)),
    ("claro-inicio", CLARO, (0, 760)),
    ("claro-extrato", CLARO + "&aba=1", (0,)),
    ("claro-investimentos", CLARO + "&aba=3", (0,)),
    ("claro-documentos", CLARO + "&tela=docs", (0,)),
]


class Mudo(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *_):
        pass


def main():
    site, saida = sys.argv[1], sys.argv[2]
    os.makedirs(saida, exist_ok=True)
    # o site é compilado para ficar em /carteira-app/
    raiz = os.path.join(saida, ".site")
    os.makedirs(raiz, exist_ok=True)
    alvo = os.path.join(raiz, "carteira-app")
    if not os.path.lexists(alvo):
        os.symlink(os.path.abspath(site), alvo)
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 8080), functools.partial(Mudo, directory=raiz))
    threading.Thread(target=srv.serve_forever, daemon=True).start()

    with sync_playwright() as p:
        nav = p.chromium.launch(
            executable_path="/usr/bin/google-chrome",
            args=["--no-sandbox", "--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--hide-scrollbars"],
        )
        for nome, q, rolagens in TELAS:
            ctx = nav.new_context(viewport={"width": 360, "height": 760}, device_scale_factor=2, locale="pt-BR", timezone_id="America/Sao_Paulo")
            pg = ctx.new_page()
            try:
                pg.goto(f"http://127.0.0.1:8080/carteira-app/?demo=1{q}", timeout=60000)
                pg.wait_for_selector("flt-glass-pane, flutter-view", timeout=60000, state="attached")
                pg.wait_for_timeout(6000)
                onde = 0
                for i, r in enumerate(rolagens):
                    if r != onde:
                        pg.mouse.move(180, 380)
                        passos = max(1, abs(r - onde) // 120)
                        for _ in range(passos):
                            pg.mouse.wheel(0, (r - onde) / passos)
                            pg.wait_for_timeout(30)
                        onde = r
                        pg.wait_for_timeout(1000)
                    pg.screenshot(path=os.path.join(saida, f"{nome}-{i + 1}.png" if len(rolagens) > 1 else f"{nome}.png"))
                print("ok", nome)
            except Exception as e:  # um print que falha não atrapalha os outros
                print("falhou", nome, str(e)[:200])
            finally:
                ctx.close()
        nav.close()
    os.unlink(alvo)
    os.rmdir(raiz)


main()

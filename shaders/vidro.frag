#version 460 core
precision highp float;
#include <flutter/runtime_effect.glsl>

// Vidro com espessura. Cada peça é desenhada de uma vez só: a sombra, a luz que
// atravessa e cai embaixo, a grossura (a borda de baixo, verde como a de um vidro
// de verdade), a face da frente, o chanfro com brilho e a luz da cena.
//
// Tudo em dp; (0,0) é o canto de cima à esquerda da peça. A saída já vem
// multiplicada pelo alfa.
uniform vec2 uTam;     // tamanho da peça
uniform vec2 uPos;     // posição da peça na tela
uniform vec2 uTela;    // tamanho da tela
uniform vec2 uLuz;     // inclinação do celular, de -1 a 1
uniform float uRaio;   // cantos
uniform float uEsp;    // grossura (quanto a borda de baixo aparece)
uniform float uBisel;  // largura do chanfro
uniform float uTipo;   // 0 placa, 1 poço, 2 gema (cor própria), 3 flutuante, 4 botão de vidro
uniform float uPx;     // tamanho de 1 pixel em dp
uniform float uForca;  // força da luz (1 = normal)
uniform float uEscuro; // 1 no tema escuro, 0 no claro
uniform float uAlfa;   // quanto a face cobre o que está atrás (flutuante)
uniform vec4 uCor;     // cor da peça; o alfa diz quanto ela pinta o vidro

out vec4 fragColor;

float sdCaixa(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + r;
  return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

// direção para fora, na borda mais próxima
vec2 normalCaixa(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + r;
  vec2 s = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
  if (q.x > 0.0 && q.y > 0.0) return s * normalize(q + vec2(1e-4));
  return q.x > q.y ? vec2(s.x, 0.0) : vec2(0.0, s.y);
}

float quad(float x) { return x * x; }

float mancha(vec2 q, vec2 c, float s) {
  vec2 d = q - c;
  return exp(-dot(d, d) / (2.0 * s * s));
}

// as luzes da cena, fixas na tela (medidas em larguras de tela); iguais às do fundo.frag
vec3 cena(vec2 tela) {
  vec2 q = tela / uTela.x;
  float H = uTela.y / uTela.x;
  vec2 v = uLuz * 0.07;
  vec3 c = vec3(0.24, 0.62, 0.30) * 0.17 * mancha(q, vec2(1.06, 0.12 * H) + v, 0.36);
  c += vec3(0.04, 0.56, 0.40) * 0.17 * mancha(q, vec2(-0.14, 0.46 * H) + v * 0.7, 0.42);
  c += vec3(0.08, 0.44, 0.48) * 0.13 * mancha(q, vec2(1.04, 0.80 * H) + v * 0.5, 0.42);
  c += vec3(0.62, 0.68, 0.80) * 0.07 * mancha(q, vec2(0.16, -0.06) + v, 0.44);
  return c;
}

// no escuro a luz soma; no claro ela tinge o branco
vec3 iluminar(vec3 base, vec3 luz) {
  float m = max(luz.r, max(luz.g, luz.b));
  return mix(base - (vec3(m) - luz) * 1.0, base + luz, uEscuro);
}

// grão finíssimo: tira as faixas dos degradês escuros
float grao(vec2 p) {
  return (fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 meio = uTam * 0.5;
  vec2 c = p - meio;
  float r = min(uRaio, min(meio.x, meio.y));
  float d = sdCaixa(c, meio, r);
  float dentro = clamp(0.5 - d / uPx, 0.0, 1.0);
  float e = max(-d, 0.0);                       // distância até a borda, por dentro
  float alt = clamp(p.y / uTam.y, 0.0, 1.0);
  float g = grao(p / uPx);
  vec4 o = vec4(0.0);

  if (uTipo > 0.5 && uTipo < 1.5 && uEsp > 0.0) {
    // ---- poço fundo: um corte na lâmina. Aparece a parede do corte (verde, como a
    // grossura dos cartões), a sombra que a beirada joga no fundo e a luz que
    // atravessa o vidro e se junta embaixo. Ao inclinar o celular, o fundo anda
    // em relação à beirada e a sombra acompanha.
    if (dentro <= 0.0) { fragColor = vec4(0.0); return; }
    vec2 n = normalCaixa(c, meio, r);
    float cima = max(-n.y, 0.0), baixo = max(n.y, 0.0), lados = abs(n.x);
    vec2 desv = vec2(uLuz.x * 5.0, uEsp + uLuz.y * 3.5);
    float dF = sdCaixa(c - desv, meio, r);            // contorno do fundo, visto pela abertura
    float chao = clamp(0.5 - dF / uPx, 0.0, 1.0);
    float t = clamp(e / max(e + dF, 1e-3), 0.0, 1.0); // na parede: 0 na beirada, 1 no fundo
    float saida = 0.35 + 0.65 * exp(-quad((p.x / uTam.x - 0.62 + uLuz.x * 0.35) / 0.34));
    float f = max(-dF, 0.0);                          // distância até a parede, no fundo

    // sombra jogada pela beirada: larga e macia, mais o contato junto da parede
    vec2 jog = desv + vec2(4.0 - uLuz.x * 9.0, uEsp * 1.4 + 3.0 - uLuz.y * 5.0);
    float som = smoothstep(-15.0, 9.0, sdCaixa(c - jog, meio, r));
    float contato = exp(-f / 2.4) * (cima + 0.35 * lados);
    float luzF = exp(-e / 15.0) * baixo * saida;      // luz verde que se junta embaixo

    // fundo fosco: quase não deixa passar o reflexo da superfície
    vec3 base = mix(mix(vec3(0.905, 0.952, 0.922), vec3(0.940, 0.976, 0.952), alt), mix(vec3(0.052, 0.061, 0.064), vec3(0.074, 0.088, 0.089), alt), uEscuro);
    base = mix(base, uCor.rgb, uCor.a);
    o = vec4(base, 1.0) * 0.82;
    float aS = mix(0.150, 0.52, uEscuro) * som + mix(0.10, 0.22, uEscuro) * contato;
    o = mix(o, vec4(vec3(0.0, 0.20, 0.13) * (1.0 - uEscuro), 1.0), aS);
    o = mix(o, vec4(0.50, 0.90, 0.61, 1.0), 0.20 * luzF * (1.0 - uEscuro));
    o.rgb += vec3(0.24, 0.80, 0.42) * 0.085 * luzF * uEscuro;

    // parede do corte
    vec3 parE = mix(vec3(0.20, 0.46, 0.27), vec3(0.03, 0.12, 0.08), pow(t, 0.75)) * (0.45 + 0.75 * saida);
    vec3 parC = mix(vec3(0.70, 0.87, 0.72), vec3(0.45, 0.67, 0.53), pow(t, 0.9)) + 0.05 * saida;
    o = mix(vec4(mix(parC, parE, uEscuro), 1.0), o, chao);

    // quinas: a de cima pega um fio de sombra; a de baixo, um fio de luz
    float fio = exp(-quad((e - 0.55 * uPx) / (0.85 * uPx)));
    o = mix(o, vec4(0.02, 0.10, 0.06, 1.0), fio * mix(0.16, 0.45, uEscuro) * (cima + 0.35 * lados));
    float labio = fio * (baixo + 0.30 * lados * (1.0 - cima));
    o = mix(o, vec4(1.0), 0.95 * labio * (1.0 - uEscuro));
    o.rgb += vec3(0.80, 1.0, 0.82) * 0.30 * labio * saida * uEscuro;
    o *= dentro;
    fragColor = o + vec4(vec3(g), 0.0) * dentro;
    return;
  }

  if (uTipo > 0.5 && uTipo < 1.5) {
    // ---- poço: um rebaixo no vidro
    vec2 n = normalCaixa(c, meio, r);
    float cima = max(-n.y, 0.0), baixo = max(n.y, 0.0), lados = abs(n.x);
    float funda = 0.42 * exp(-e / 5.0) * (cima + 0.35 * lados) + 0.22 * exp(-e / 1.6) * (cima + 0.5 * lados);
    float aE = clamp(mix(0.30, 0.20, alt) + funda, 0.0, 0.85);
    float aC = 0.045 + 0.13 * exp(-e / 4.5) * (cima + 0.35 * lados) + 0.10 * exp(-e / 1.3) * (cima + 0.4 * lados);
    float a = mix(aC, aE, uEscuro);
    vec3 tinta = uCor.rgb * uCor.a;
    // no claro, a sombra do rebaixo tingido puxa para a cor dele (senão fica encardida)
    vec3 sombraC = mix(vec3(0.05, 0.09, 0.08), uCor.rgb * 0.62, clamp(uCor.a * 6.0, 0.0, 0.85));
    o = vec4(tinta * (1.0 - a) + sombraC * a * (1.0 - uEscuro), a + uCor.a * (1.0 - a));
    // lábio de luz embaixo: a quina do rebaixo pega a luz
    float linha = exp(-quad((e - 0.6 * uPx) / (0.9 * uPx)));
    float labio = linha * mix(0.95 * baixo + 0.30 * lados, 0.20 * baixo + 0.05 * lados, uEscuro);
    o = mix(o, vec4(1.0), labio * (1.0 - uEscuro));
    o.rgb += vec3(0.92, 1.0, 0.90) * labio * uEscuro;
    o *= dentro;
    fragColor = o + vec4(vec3(g), 0.0) * dentro;
    return;
  }

  // a grossura: a mesma forma, um pouco mais para baixo
  vec2 desc = vec2(0.0, uEsp);
  float dT = sdCaixa(c - desc, meio, r);
  float tras = clamp(0.5 - dT / uPx, 0.0, 1.0);
  float tw = clamp(d / max(d - dT, 1e-3), 0.0, 1.0);

  // luz principal: de cima e um pouco da esquerda; muda com a inclinação
  vec3 L = normalize(vec3(-0.42 + uLuz.x * 0.9, -0.80 + uLuz.y * 0.7, 0.62));

  if (uTipo > 1.5 && uTipo < 2.5) {
    // ---- gema: cor própria, levemente convexa; a luz entra por cima e se junta
    // embaixo, como numa bala de vidro
    vec2 n = normalCaixa(c, meio, r);
    float sombra = 0.46 * pow(smoothstep(13.0, -6.0, sdCaixa(c - vec2(0.0, uEsp + 5.0), meio - vec2(3.0), r)), 1.3);
    float neutro = 1.0 - (max(uCor.r, max(uCor.g, uCor.b)) - min(uCor.r, min(uCor.g, uCor.b)));
    vec3 halo = uCor.rgb * mix(0.34, 0.08, neutro * neutro) * mix(0.55, 1.0, uEscuro)
        * pow(smoothstep(18.0, -8.0, sdCaixa(c - vec2(0.0, uEsp + 7.0), meio - 6.0, r)), 1.5) * uForca;
    float hm = max(halo.r, max(halo.g, halo.b));
    o = vec4(halo, max(sombra * mix(0.42, 1.0, uEscuro), hm * (1.0 - uEscuro)));
    o = mix(o, vec4(uCor.rgb * mix(0.74, 0.46, tw), 1.0), tras);
    vec3 f = mix(uCor.rgb + (1.0 - uCor.rgb) * 0.20, uCor.rgb * 0.95, smoothstep(0.0, 0.75, alt));
    f += (uCor.rgb * 0.45 + 0.10) * 0.55 * exp(-e / (uBisel * 0.9)) * max(n.y, 0.0) * (1.0 - uCor.rgb * 0.6);
    float cimaL = max(dot(n, normalize(L.xy)), 0.0);
    f += (1.0 - f) * 0.62 * exp(-quad((e - 0.75 * uPx) / uPx)) * cimaL * cimaL;
    f += (1.0 - f) * 0.14 * exp(-e / (uBisel * 0.7)) * cimaL;
    o = mix(o, vec4(f, 1.0), dentro);
    fragColor = o * uAlfa + vec4(vec3(g), 0.0) * max(dentro, tras);
    return;
  }

  // ---- placa (cartões), flutuante (menu, folhas) e botão de vidro
  float pequeno = uTipo > 3.5 ? 1.0 : 0.0;
  // vidro tingido (cor viva): a borda e a luz que cai saem na própria cor
  float cMax = max(uCor.r, max(uCor.g, uCor.b)), cMin = min(uCor.r, min(uCor.g, uCor.b));
  float viva = smoothstep(0.10, 0.36, cMax - cMin) * min(uCor.a * 1.7, 1.0);
  vec3 corViva = uCor.rgb / max(cMax, 1e-3);
  float saida = 0.35 + 0.65 * exp(-quad((p.x / uTam.x - 0.62 + uLuz.x * 0.35) / 0.34));

  if (dentro < 1.0) {
    float macio = mix(30.0, 14.0, pequeno);
    float dS1 = sdCaixa(c - vec2(0.0, uEsp + mix(15.0, 5.0, pequeno)), meio - vec2(mix(5.0, 2.0, pequeno), mix(4.0, 2.0, pequeno)), r);
    float dS2 = sdCaixa(c - vec2(0.0, uEsp + 2.5), meio - vec2(0.5), r);
    float longe = smoothstep(macio, -14.0, dS1), perto = smoothstep(6.0, -2.0, dS2);
    // a luz que atravessou o vidro e caiu no fundo, logo abaixo
    float queda = exp(-max(dT, 0.0) / 7.0) * smoothstep(-0.2, 1.0, normalCaixa(c - desc, meio, r).y) * saida * uForca;
    vec4 noEscuro = vec4(mix(vec3(0.30, 0.86, 0.46), corViva, viva) * 0.16 * queda, clamp(0.50 * pow(longe, 1.5) + 0.34 * perto, 0.0, 0.9));
    float sc = 0.17 * pow(longe, 1.4) + 0.10 * perto;
    vec4 noClaro = vec4(vec3(0.06, 0.13, 0.10) * sc, sc) + vec4(mix(vec3(0.36, 0.80, 0.46), corViva, viva), 1.0) * 0.13 * queda;
    o = mix(noClaro, noEscuro, uEscuro);

    // a grossura: verde, mais clara onde a luz sai
    vec3 parede = mix(vec3(0.30, 0.62, 0.36), vec3(0.05, 0.22, 0.15), pow(tw, 0.7)) * (0.40 + 0.95 * saida) * uForca;
    parede += vec3(0.75, 1.0, 0.55) * 0.35 * saida * exp(-quad(d / (0.9 * uPx)));
    vec3 paredeC = mix(vec3(0.72, 0.90, 0.72), vec3(0.45, 0.70, 0.53), pow(tw, 0.8)) + 0.10 * saida;
    vec3 paredeV = mix(mix(uCor.rgb, vec3(1.0), 0.12) * mix(0.94, 0.72, pow(tw, 0.8)),
                       corViva * mix(0.74, 0.34, pow(tw, 0.7)) * (0.45 + 0.75 * saida), uEscuro);
    o = mix(o, vec4(mix(mix(paredeC, parede, uEscuro), paredeV, viva), 1.0), tras);
  }

  if (dentro > 0.0) {
    float desce = smoothstep(0.0, 1.0, alt);
    vec3 corpo = mix(mix(vec3(1.0), vec3(0.972, 0.977, 0.975), desce), mix(vec3(0.142, 0.147, 0.162), vec3(0.094, 0.097, 0.108), desce), uEscuro);
    corpo = mix(corpo, uCor.rgb * mix(mix(1.03, 0.96, desce), mix(1.08, 0.86, desce), uEscuro), uCor.a);
    vec2 tela = uPos + p;
    vec3 f;

    if (e < 64.0) {
      vec2 n = normalCaixa(c, meio, r);
      // chanfro: um quarto de círculo na beirada
      float x = 1.0 - clamp(e / uBisel, 0.0, 1.0);
      vec3 N = vec3(n * x, sqrt(max(1.0 - x * x, 0.0)));
      f = iluminar(corpo, cena(tela - N.xy * 46.0) * uForca);   // o chanfro entorta o que está atrás

      float paraLuz = dot(n, normalize(L.xy));
      float b1 = pow(max(dot(N, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 90.0) * x;
      float b2 = pow(max(dot(N, normalize(vec3(-L.xy, L.z + 1.0))), 0.0), 70.0) * x;
      float fio = exp(-quad((e - 0.55 * uPx) / (0.85 * uPx)));
      float topo = max(-n.y, 0.0) * (0.55 + 0.45 * exp(-quad((p.x / uTam.x - 0.30 - uLuz.x * 0.4) / 0.36)));

      // escuro: luz espalhada perto das beiradas iluminadas, brilho do chanfro (o
      // do lado da luz e o reflexo do lado oposto), quina e fio de luz no alto
      vec3 fe = f;
      fe += vec3(0.80, 0.95, 0.85) * 0.085 * exp(-e / 13.0) * max(paraLuz, 0.0);
      fe += vec3(0.35, 0.95, 0.50) * 0.060 * exp(-e / 10.0) * max(-paraLuz, 0.0) * saida;
      fe += vec3(1.0, 1.0, 0.97) * b1 * 0.55 * uForca;
      fe += vec3(0.62, 1.0, 0.60) * b2 * 0.18 * uForca;
      fe += vec3(0.85, 0.95, 0.90) * quad(x * x) * (0.05 + 0.20 * max(paraLuz, 0.0));
      fe += vec3(1.0) * fio * (0.10 + 0.34 * topo);

      // claro: a beirada escurece de leve (é ela que desenha o vidro no branco) e a quina brilha
      vec3 fc = f - vec3(0.13, 0.08, 0.11) * (0.55 * exp(-e / 5.0) * max(-paraLuz, 0.0) + 0.16 * exp(-e / 7.0));
      fc = mix(fc, vec3(1.0), clamp(b1 * 0.9 + fio * (0.35 + 0.65 * topo), 0.0, 1.0));
      f = mix(fc, fe, uEscuro);
    } else {
      f = iluminar(corpo, cena(tela) * uForca);
    }

    // reflexo de janela em diagonal, preso à tela (continua de um cartão para o do
    // lado): uma faixa fina e, logo depois, uma larga que começa seca e some devagar
    float s = dot(vec2(tela.x, p.y), vec2(0.87, 0.50)) - (uTela.x * 0.42 + uLuz.x * 70.0 + (uPos.y / uTela.y - 0.4) * 130.0);
    float faixa = smoothstep(0.0, 1.5, s) * smoothstep(130.0, 0.0, s) + 0.55 * smoothstep(-24.0, -22.5, s) * smoothstep(-13.0, -14.5, s);
    f += vec3((1.0 - pequeno) * mix(0.030, 0.026, uEscuro) * faixa);

    o = mix(o, vec4(f, 1.0) * uAlfa, dentro);
  }
  fragColor = o + vec4(vec3(g), 0.0) * max(dentro, tras);
}

#version 460 core
// Arco de vidro: o trilho cavado (tipo 0) e o gel colorido que corre dentro dele
// (tipo 1). Usado no anel do limite e nas roscas dos gráficos.
precision highp float;
#include <flutter/runtime_effect.glsl>

uniform vec2 uCentro;
uniform float uRaio;   // raio do meio da faixa
uniform float uMeia;   // metade da largura da faixa
uniform float uIni;    // começo e tamanho do arco, em radianos
uniform float uVarre;
uniform float uCanto;  // arredondado das pontas
uniform float uBisel;  // largura da beirada curva (igual a uMeia: tubo)
uniform float uTipo;
uniform float uPx;
uniform float uEscuro;
uniform float uForca;  // brilho que o gel joga em volta
uniform float uAlfa;
uniform vec4 uCorA;    // três cores ao longo do arco
uniform vec4 uCorB;
uniform vec4 uCorC;

out vec4 fragColor;

const float PI = 3.14159265;

float sdCaixa(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + r;
  return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

vec2 normalCaixa(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + r;
  vec2 s = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
  if (q.x > 0.0 && q.y > 0.0) return s * normalize(q + vec2(1e-4));
  return q.x > q.y ? vec2(s.x, 0.0) : vec2(0.0, s.y);
}

float quad(float x) { return x * x; }

float grao(vec2 p) { return (fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0; }

void main() {
  vec2 pos = FlutterFragCoord().xy;
  vec2 p = pos - uCentro;
  float dist = length(p);
  vec2 fora = p / max(dist, 1e-3);
  vec2 lado = vec2(-fora.y, fora.x);
  float ang = atan(p.y, p.x) - (uIni + uVarre * 0.5);
  ang = mod(ang + PI, 2.0 * PI) - PI;
  // o arco aberto como se fosse uma faixa reta
  vec2 q = vec2(ang * uRaio, dist - uRaio);
  vec2 b = vec2(uVarre * 0.5 * uRaio, uMeia);
  float inteiro = step(6.2, uVarre);
  float r = min(uCanto, min(b.x, b.y));
  float d = mix(sdCaixa(q, b, r), abs(q.y) - uMeia, inteiro);
  vec2 nl = mix(normalCaixa(q, b, r), vec2(0.0, q.y < 0.0 ? -1.0 : 1.0), inteiro);
  vec2 n = lado * nl.x + fora * nl.y;
  float dentro = clamp(0.5 - d / uPx, 0.0, 1.0);
  float e = max(-d, 0.0);
  float g = grao(pos / uPx);

  if (uTipo < 0.5) {
    // trilho cavado: sombra da beirada de cima, fio de luz na de baixo
    float cima = max(-n.y, 0.0), baixo = max(n.y, 0.0), lados = abs(n.x);
    float aE = clamp(0.30 + 0.40 * exp(-e / 4.5) * (cima + 0.35 * lados) + 0.22 * exp(-e / 1.6) * (cima + 0.5 * lados), 0.0, 0.85);
    float aC = 0.055 + 0.13 * exp(-e / 4.0) * (cima + 0.35 * lados) + 0.10 * exp(-e / 1.3) * (cima + 0.4 * lados);
    float a = mix(aC, aE, uEscuro);
    vec4 o = vec4(vec3(0.05, 0.09, 0.08) * a * (1.0 - uEscuro), a);
    float linha = exp(-quad((e - 0.6 * uPx) / (0.9 * uPx)));
    float labio = linha * mix(0.95 * baixo + 0.30 * lados, 0.20 * baixo + 0.05 * lados, uEscuro);
    o = mix(o, vec4(1.0), labio * (1.0 - uEscuro));
    o.rgb += vec3(0.92, 1.0, 0.90) * labio * uEscuro;
    fragColor = (o + vec4(vec3(g), 0.0)) * dentro * uAlfa;
    return;
  }

  // gel
  float s = clamp(ang / max(uVarre, 1e-3) + 0.5, 0.0, 1.0);
  vec3 cor = s < 0.5 ? mix(uCorA.rgb, uCorB.rgb, s * 2.0) : mix(uCorB.rgb, uCorC.rgb, s * 2.0 - 1.0);
  // luz da própria cor em volta e sombra curta embaixo
  float longe = max(d, 0.0);
  // some por completo antes da borda da área desenhada
  float halo = exp(-longe / (uMeia * 0.9)) * smoothstep(uMeia * 2.3, uMeia * 0.3, longe) * 0.46 * uForca;
  float cai = 0.30 * smoothstep(uMeia * 0.9, 0.0, longe) * max(n.y, 0.0);
  vec4 o = vec4(cor * halo * mix(0.45, 1.0, uEscuro), max(cai * mix(0.35, 1.0, uEscuro), halo * (1.0 - uEscuro) * 0.5));
  // corpo arredondado, com a luz vindo de cima
  float x = 1.0 - clamp(e / uBisel, 0.0, 1.0);
  x = x * x * (1.5 - 0.5 * x);
  vec3 N = vec3(n * x, sqrt(max(1.0 - x * x, 0.0)));
  vec3 L = normalize(vec3(-0.30, -0.78, 0.72));
  float dif = dot(N, L);
  vec3 f = cor * mix(mix(0.80, 1.06, smoothstep(-0.1, 0.95, dif)), mix(0.56, 1.05, smoothstep(-0.2, 0.95, dif)), uEscuro);
  // a cor acende na beirada de baixo (luz que atravessa o gel)
  f += cor * 0.34 * x * x * max(n.y, 0.0);
  // reflexo macio no alto
  float refl = pow(max(dot(N, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 26.0);
  f += (1.0 - f) * refl * mix(0.42, 0.34, uEscuro);
  f += (1.0 - f) * 0.40 * exp(-quad((e - 0.9 * uPx) / (1.1 * uPx))) * max(-n.y, 0.0);
  o = mix(o, vec4(f, 1.0), dentro);
  fragColor = (o + vec4(vec3(g), 0.0) * dentro) * uAlfa;
}

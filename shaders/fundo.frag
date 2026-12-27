#version 460 core
precision highp float;
#include <flutter/runtime_effect.glsl>

// O ambiente atrás do vidro: grafite com luzes verdes suaves, fixas na tela.
// Também desenha a "névoa" (o próprio fundo, aparecendo aos poucos) por cima da
// lista perto do cabeçalho e do menu, para o conteúdo sumir na distância.
uniform vec2 uPos;     // canto do desenho na tela
uniform vec2 uTela;    // tamanho da tela
uniform vec2 uLuz;     // inclinação do celular, de -1 a 1
uniform vec2 uRampa;   // altura em que a névoa é zero e em que é total (iguais = fundo inteiro)
uniform float uPx;     // tamanho de 1 pixel em dp
uniform float uEscuro; // 1 no tema escuro, 0 no claro
uniform float uAlfa;   // força da névoa

out vec4 fragColor;

float mancha(vec2 q, vec2 c, float s) {
  vec2 d = q - c;
  return exp(-dot(d, d) / (2.0 * s * s));
}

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

float grao(vec2 p) {
  return (fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 tela = uPos + p;
  float alt = clamp(tela.y / uTela.y, 0.0, 1.0);
  vec3 luz = cena(tela);
  vec3 escuro = mix(vec3(0.078, 0.082, 0.094), vec3(0.047, 0.050, 0.057), alt) + luz * 0.70;
  float m = max(luz.r, max(luz.g, luz.b));
  vec3 claro = mix(vec3(0.940, 0.946, 0.949), vec3(0.898, 0.908, 0.913), alt) - (vec3(m) - luz) * 1.15;
  vec3 f = mix(claro, escuro, uEscuro) + grao(tela / uPx);
  float a = 1.0;
  if (abs(uRampa.y - uRampa.x) > 0.01) {
    float t = clamp((p.y - uRampa.x) / (uRampa.y - uRampa.x), 0.0, 1.0);
    a = t * t * (3.0 - 2.0 * t) * uAlfa;
  }
  fragColor = vec4(f * a, a);
}

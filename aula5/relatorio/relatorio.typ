#import "@preview/codly:1.3.0": *
#import "@preview/codly-languages:0.1.1": *
#import "@preview/gentle-clues:1.2.0": *
#show: codly-init.with()

#set page(margin: 1.5cm)
#set text(font: "Barlow")

#show heading.where(level: 1): set text(size: 20pt)

#codly(
  number-format: none,
  languages: (
    saída: (name: "saída", color: rgb("#84B9C4"), zebra-fill: none),
    c: (name: "cpar", color: rgb("#5C85D6"), zebra-fill: none),
  ),
)

#table(
  columns: (auto, 1fr, auto, auto),
  [*Nome*], [Alan José dos Santos], [*NUSP*], [13695956],
  [PCS3868], table.cell(colspan: 3)[Sistemas de Computação de Alto Desempenho],
)

#align(center)[
  = Prevenção de Deadlock no CPAR e Paralelismo com OpenMP\
  #text(size: 13pt)[Aula 5]

  \
]

= Conceitos Teóricos: Prevenção de Deadlock e OpenMP

- *Tratamento e Prevenção de Deadlock*: O deadlock ocorre quando duas ou mais tarefas ficam bloqueadas indefinidamente aguardando recursos mantidos umas pelas outras. Para haver deadlock, quatro condições de Coffman devem estar presentes simultaneamente: exclusão mútua, alocação e espera, não-preempção e espera circular. Ao quebrar a condição de espera circular através da *solução assimétrica* no Jantar dos Filósofos, garante-se que a execução prossiga livre de deadlocks e starvation.
- *Programação Paralela com OpenMP*: API baseada em diretivas de compilação (`#pragma omp ...`) para modelos de memória compartilhada em C/C++. Facilita o paralelismo de laços (`#pragma omp parallel for`), gerenciamento de escopo de variáveis (`shared`, `private`) e redução concorrente (`reduction(+:var)`).

= Exercício 1: #text(size: 15pt)[Prevenção de Deadlock no Jantar dos Filósofos com CPAR]

== Análise do Problema Original (`aula5-ex-deadlock.cpar`)
Na versão original fornecida, cada um dos 5 filósofos solicitava primeiro o garfo à esquerda (`fork[i]`) e em seguida o garfo à direita (`fork[(i+1)%5]`). Caso todos os filósofos solicitassem o primeiro garfo ao mesmo tempo, formava-se uma cadeia circular de dependências, resultando em *deadlock*.

== Estratégia de Solução Assimétrica
Para eliminar a possibilidade de deadlock e starvation:
- Os filósofos de 0 a 3 mantêm o protocolo padrão: alocam o garfo à esquerda `fork[i]` e depois o garfo à direita `fork[i+1]`.
- O filósofo 4 inverte a ordem de requisição dos garfos: aloca primeiro o garfo à direita `fork[0]` e depois o garfo à esquerda `fork[4]`.
- Essa assimetria quebra a quarta condição de Coffman (espera circular), garantindo que pelo menos um filósofo consiga adquirir ambos os garfos e concluir sua refeição.

== Código Desenvolvido (`exercicio1.cpar`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>

shared Semaph fork[5];
int p;
shared int x[5], y[5];

void thinking(i) int i; {
  int a[1000], b[1000];
  for (p = 0; p < 1000; p++) a[p] = p;
  b[0] = 10;
  for (p = 1; p < 1000; p++) {
    a[p] = (a[p] + b[p - 1] + p) % 14;
    b[p] = 2 * a[p] + 7;
  }
  x[i] = b[99];
}

void eating(i) int i; {
  int a[1000], b[1000];
  printf("Philosopher %d eating\n", i); fflush(stdout);
  for (p = 0; p < 100; p++) a[p] = p;
  b[0] = 10;
  for (p = 1; p < 100; p++) {
    a[p] = (a[p] + b[p - 1] + p) % 15;
    b[p] = 2 * a[p] + 7;
  }
  y[i] = b[9];
}

void Philosopher(i) int i; {
  int k;
  for (k = 0; k < 1000; k++) {
    thinking(i);
    if (i == 4) {
      lock(&fork[0]); lock(&fork[4]);
    } else {
      lock(&fork[i]); lock(&fork[i + 1]);
    }
    eating(i);
    if (i == 4) {
      unlock(&fork[0]); unlock(&fork[4]);
    } else {
      unlock(&fork[i]); unlock(&fork[i + 1]);
    }
  }
}

task spec dinner();
task body dinner() {
  int i;
  forall i = 0 to 4 Philosopher(i);
}

main() {
  int i;
  for (i = 0; i < 5; i++) create_sem(&fork[i], 1);
  create 5, dinner(); wait_all();
  for (i = 0; i < 5; i++) rem_sem(&fork[i]);
  printf("x[0]=%d x[1]=%d x[2]=%d x[3]=%d x[4]=%d\n", x[0], x[1], x[2], x[3], x[4]);
  printf("y[0]=%d y[1]=%d y[2]=%d y[3]=%d y[4]=%d\n", y[0], y[1], y[2], y[3], y[4]);
  return 0;
}
```

== Resultado de Execução
#codly(zebra-fill: none)
```saída
x[0]=13 x[1]=13 x[2]=13 x[3]=13 x[4]=13
y[0]=29 y[1]=29 y[2]=29 y[3]=29 y[4]=29
```

#info(title: [Análise Exercício 1])[
  A execução completou as 1000 iterações para os 5 filósofos sem nenhum travamento, confirmando a eliminação completa de deadlocks.
]

= Exercício 2: #text(size: 15pt)[Contagem de Ocorrências em Matriz com OpenMP]

== Estratégia de Paralelização com OpenMP
O Exercício 2 exige a inicialização de uma matriz `A[1000][1000]` de inteiros com a fórmula `A[i][j] = (2 * i - j) % 1000` e a busca concorrente de um elemento digitado, contando suas ocorrências:
- *Inicialização Paralela*: Utiliza `#pragma omp parallel for shared(A) private(i, j)` para paralelizar o preenchimento das linhas da matriz.
- *Busca com Redução*: Utiliza a cláusula `reduction(+:ocorrencias)` na diretiva `#pragma omp parallel for` para que cada thread conte localmente suas correspondências e acumule no total ao final sem condições de corrida.

== Código Desenvolvido (`exercicio2.c`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include <omp.h>
#include "mede_time.h"

int A[1000][1000];

void init_matrix() {
  int i, j;
  #pragma omp parallel for shared(A) private(i, j)
  for (i = 0; i < 1000; i++) {
    for (j = 0; j < 1000; j++) {
      A[i][j] = (2 * i - j) % 1000;
    }
  }
}

int busca(int x) {
  int i, j, ocorrencias = 0;
  #pragma omp parallel for shared(A, x) private(i, j) reduction(+:ocorrencias)
  for (i = 0; i < 1000; i++) {
    for (j = 0; j < 1000; j++) {
      if (A[i][j] == x) ocorrencias++;
    }
  }
  return ocorrencias;
}

int main(int argc, char **argv) {
  int target, total;
  init_matrix();
  target = (argc > 1) ? atoi(argv[1]) : 15;

  TIMER_CLEAR; TIMER_START;
  total = busca(target);
  TIMER_STOP;

  printf("%d: %d\n", target, total);
  printf("Tempo OpenMP: %12.7f s\n", TIMER_ELAPSED);
  return 0;
}
```

== Resultado de Execução
#codly(zebra-fill: none)
```saída
15: 992
Tempo OpenMP:    0.0009730 s

27: 986
Tempo OpenMP:    0.0047990 s
```

#info(title: [Análise Exercício 2])[
  Os valores obtidos para a busca de 15 (992 ocorrências) e 27 (986 ocorrências) correspondem exatamente aos resultados esperados especificados no enunciado da aula.
]

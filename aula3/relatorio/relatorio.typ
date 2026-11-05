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
  = Programação Paralela e Estratégias no CPAR\
  #text(size: 13pt)[Aula 3]

  \
]


= O Sistema CPAR e Conceitos de Paralelização

O *CPAR* é uma extensão da linguagem C para sistemas de memória compartilhada que suporta dois modelos de paralelismo:

- *Macrotasking*: Divisão do programa em tarefas (`task spec` e `task body`). O processo principal aloca um conjunto de processadores (`create n, tarefa()`) e sincroniza com `wait_proc` ou `wait_all`.
- *Microtasking*: Divisão do trabalho interno de uma tarefa entre suas threads.
  - *Paralelismo Homogêneo*: Realizado com o laço `forall`, onde as iterações do laço são particionadas estaticamente (*pre-scheduling*) entre as threads.
  - *Paralelismo Heterogêneo*: Realizado com os blocos `cobegin ... also ... coend` (no `main`) ou `parbegin ... also ... parend` (em tarefas), onde seções distintas de código executam concorrentemente.
- *Memória Compartilhada*: Declarada com a palavra-chave `shared`, permitindo acesso concorrente entre tarefas ou microtarefas.

= Exercício 1: #text(size: 15pt)[Grafo de Tarefas e Paralelismo Heterogêneo]

== Estratégia de Paralelização
O Exercício 1 exige a implementação de um grafo de dependência contendo seções sequenciais (`seq1`, `seq2`, `seq3`) e 6 tarefas paralelas (`tar1` a `tar6`).

Para respeitar as dependências:
- O processo principal executa `seq1` ("Seq1\n") e entra em um bloco `cobegin ... also ... coend` dividindo a execução em dois ramos paralelos:
  - *Ramo Esquerdo*: Executa `tar1` ('a' 10x) e `tar2` ('b' 10x) em paralelo, aguarda o término via `wait_proc`, imprime `seq2` ("Seq2\n"), e executa `tar5` ('e' 10x) e `tar6` ('f' 10x) em paralelo.
  - *Ramo Direito*: Executa `tar3` ('c' 10x) e `tar4` ('d' 10x) em paralelo, aguarda o término e imprime `seq3` ("Seq3\n").
- O bloco `coend` aguarda ambos os ramos terminarem antes da finalização do programa.

== Código Desenvolvido (`exercicio1.cpar`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>

task spec tar1(); task spec tar2(); task spec tar3();
task spec tar4(); task spec tar5(); task spec tar6();

task body tar1() { int i; for (i = 0; i < 10; i++) { printf("a"); fflush(stdout); } }
task body tar2() { int i; for (i = 0; i < 10; i++) { printf("b"); fflush(stdout); } }
task body tar3() { int i; for (i = 0; i < 10; i++) { printf("c"); fflush(stdout); } }
task body tar4() { int i; for (i = 0; i < 10; i++) { printf("d"); fflush(stdout); } }
task body tar5() { int i; for (i = 0; i < 10; i++) { printf("e"); fflush(stdout); } }
task body tar6() { int i; for (i = 0; i < 10; i++) { printf("f"); fflush(stdout); } }

main() {
  printf("Seq1\n"); fflush(stdout);
  cobegin
    create 1, tar1(); create 1, tar2();
    wait_proc(tar1); wait_proc(tar2);
    printf("\nSeq2\n"); fflush(stdout);
    create 1, tar5(); create 1, tar6();
    wait_proc(tar5); wait_proc(tar6);
  also
    create 1, tar3(); create 1, tar4();
    wait_proc(tar3); wait_proc(tar4);
    printf("\nSeq3\n"); fflush(stdout);
  coend
  printf("\nFim Exercicio 1\n"); fflush(stdout);
  return 0;
}
```

== Resultado de Execução
#codly(zebra-fill: none)
```saída
Seq1
aaaaaaaaaabbbbbbbbbbcccccccccc
Seq2
ddddddddddeeeeeffffefffff
ddddddddddeeeeeffffeffffff
Seq3
eeee
Fim Exercicio 1
```

#info(title: [Análise Exercício 1])[
  A saída demonstra a intercalação das tarefas dos dois ramos paralelos ('a', 'b', 'c', 'd'), respeitando estritamente a ordem sequencial interna de cada ramo imposta pelas chamadas `wait_proc`.
]

= Exercício 2: #text(size: 15pt)[Multiplicação Paralela de Matrizes (2000x2000)]

== Estratégia de Paralelização
Para calcular $C = A times B$ em matrizes $2000 times 2000$ (`double`):
- O laço externo de linhas $i$ é paralelizado com `forall i = 0 to (size - 1)`.
- Com 4 processadores (`create 4, axb()`), o CPAR divide o laço em 4 blocos de 500 linhas por thread.
- Como as matrizes estão alocadas em memória compartilhada (`shared double`), cada thread lê qualquer posição de $A$ e $B$ e escreva exclusivamente na sua fatia de linhas em $C$, evitando a necessidade de sincronizações durante a computação.

== Código Desenvolvido (`exercicio2.cpar`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include "mede_time.h"

shared int size;
shared double a[2000][2000], b[2000][2000], c[2000][2000];

task spec init_matrix();
task body init_matrix() {
  int i, j, k;
  forall i = 0 to (size - 1) {
    for (j = 0; j < size; j++) {
      a[i][j] = 0; b[i][j] = 0;
      for (k = 0; k < size; k++) {
        a[i][j] += 0.2 * i + 1.03 * j + 1.5 * k;
        b[i][j] += 0.3 * i + 0.2 * j + 1.7 * k;
      }
      c[i][j] = 0;
    }
  }
}

task spec axb();
task body axb() {
  int i, j, k;
  forall i = 0 to (size - 1) {
    for (k = 0; k < size; k++)
      for (j = 0; j < size; j++)
        c[i][j] += a[i][k] * b[k][j];
  }
}

main(argc, argv) int argc; char **argv; {
  size = (argc > 1) ? atoi(argv[1]) : 2000;
  printf("Matriz %dx%d (4 processadores)\n", size, size);
  create 4, init_matrix(); wait_all();
  TIMER_CLEAR; TIMER_START;
  create 4, axb(); wait_all();
  TIMER_STOP;
  printf("TEMPO [%d]: %12.7f s\n", size, TIMER_ELAPSED);
  printf("c[0][0]=%f c[300][300]=%f c[1999][1999]=%f\n",
         c[0][0], c[300][300], c[1999][1999]);
  return 0;
}
```

== Resultado de Execução
#codly(zebra-fill: none)
```saída
Matriz 2000x2000 (4 processadores)
TEMPO [2000]:    0.5695130 s
c[0][0]=41263529914000000.000000 c[300][300]=43465642714000000.000000 c[1999][1999]=57023757857998176.000000
```

#info(title: [Análise Exercício 2])[
  A paralelização em 4 threads combinada à reordenação dos laços (`i, k, j`) permitiu concluir o cálculo das $8 times 10^9$ operações em apenas *0,569s*.
]

= Exercício 3: #text(size: 15pt)[Busca Paralela em Matriz com Acumulação por Thread]

== Estratégia de Paralelização
Na busca por um elemento $x$ na matriz $2000 times 2000$ (`int`), o incremento concorrente de um único contador global causaria race conditions:
- *Redução por Thread com `get_mi_id()`*:
  - Declara-se um vetor compartilhado `shared int contador[4]`.
  - Cada microtarefa obtém seu identificador `id = get_mi_id()` (de 0 a 3) e inicializa `contador[id] = 0`.
  - As linhas da matriz são divididas via `forall i = 0 to (SIZE - 1)`.
  - Ao encontrar $x$, a thread incrementa apenas a sua posição local `contador[id]++` sem travas ou conflitos de memória.
  - A thread principal soma as 4 posições do vetor ao término com `wait_all()`.

== Código Desenvolvido (`exercicio3.cpar`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include "mede_time.h"

shared int SIZE, x;
shared int a[2000][2000];
shared int contador[4];

task spec init_matrix();
task body init_matrix() {
  int i, j;
  forall i = 0 to (SIZE - 1)
    for (j = 0; j < SIZE; j++)
      a[i][j] = i * j;
}

task spec busca();
task body busca() {
  int i, j, id;
  id = get_mi_id();
  contador[id] = 0;
  forall i = 0 to (SIZE - 1) {
    for (j = 0; j < SIZE; j++) {
      if (a[i][j] == x) contador[id]++;
    }
  }
}

main(argc, argv) int argc; char **argv; {
  int total_ocorrencias = 0, k;
  SIZE = (argc > 1) ? atoi(argv[1]) : 2000;
  x = (argc > 2) ? atoi(argv[2]) : 100;

  printf("Buscando valor %d na matriz %dx%d (4 processadores)\n", x, SIZE, SIZE);
  create 4, init_matrix(); wait_all();

  TIMER_CLEAR; TIMER_START;
  create 4, busca(); wait_all();

  for (k = 0; k < 4; k++) total_ocorrencias += contador[k];
  TIMER_STOP;

  printf("TEMPO [%d]: %12.7f s\n", SIZE, TIMER_ELAPSED);
  printf("NUMERO DE OCORRENCIAS=%d\n", total_ocorrencias);
  return 0;
}
```

== Resultado de Execução
#codly(zebra-fill: none)
```saída
Buscando valor 100 na matriz 2000x2000 (4 processadores)
TEMPO [2000]:    0.0009440 s
NUMERO DE OCORRENCIAS=9
```

#info(title: [Análise Exercício 3])[
  Para $x = 100$, as combinações $i times j = 100$ na matriz de dimensão $2000 times 2000$ correspondem aos 9 pares divisores: $(1,100), (2,50), (4,25), (5,20), (10,10), (20,5), (25,4), (50,2), (100,1)$. O valor foi computado em *0,0009s*.
]


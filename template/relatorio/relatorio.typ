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
  = Sincronização e Paralelismo Pipeline no CPAR\
  #text(size: 13pt)[Aula 4]

  \
]

#show raw.where(block: false): it => box(fill: gray.transparentize(80%), inset: 2pt, radius: 20%, it)

= Conceitos Teóricos: #text(size: 15pt)[Mecanismos de Sincronização no CPAR]

A Aula 4 foca em técnicas avançadas de controle de concorrência e sincronização de processos e threads em memória compartilhada utilizando o CPAR:

- *Exclusão Mútua e Semáforos (`Semaph`)*: Utilizados para proteger seções críticas contra condições de corrida (*race conditions*). São manipulados com `create_sem(&sem, valor)`, `lock(&sem)`, `unlock(&sem)` e `rem_sem(&sem)`.
- *Sinalização via Eventos (`Event`)*: Mecanismo de notificação de um para muitos (*one-to-many*). Permite que uma tarefa sinalize a ocorrência de uma condição (`set_ev(&ev)`) e que outras tarefas aguardem a ativação (`wait_ev(&ev)`). É ideal para dependências em pipeline onde um produtor ativa múltiplos consumidores.
- *Paralelismo Pipeline*: Estratégia em que diferentes tarefas executam em paralelo em estágios encadeados, onde a tarefa posterior depende do progresso linha a linha (ou bloco a bloco) da tarefa anterior.

= Exercício 1: #text(size: 15pt)[Redução Paralela Eficiente de Soma de Vetor]

== Análise do Problema Original (`soma-erro.cpar`)
No exemplo `soma-erro.cpar`, a exclusão mútua (`lock(&S)` e `unlock(&S)`) era invocada *dentro* do laço `forall i = 0 to (SIZE-1)`. Como resultado:
- A trava era adquirida e liberada 2000 vezes sequencialmente.
- O custo de sincronização dominou a execução e serializou o laço paralelo, anulando o ganho do paralelismo.

== Estratégia de Paralelização Otimizada
Para eliminar o gargalo de sincronização:
- Aloca-se um vetor compartilhado `shared int soma_parcial[100]`.
- Cada microtarefa acumula os elementos do seu bloco diretamente em `soma_parcial[get_mi_id()]` durante a execução do laço `forall`, sem necessitar de travas.
- Após o término do laço paralelo (`wait_all()`), o processo principal soma o vetor `soma_parcial`, obtendo a redução final em $O("nprocs")$.

== Código Desenvolvido (`exercicio1.cpar`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include "mede_time.h"

#define SIZE 2000

shared int a[SIZE];
shared int soma;
shared int soma_parcial[100];

task spec init_vetor();
task body init_vetor() {
  int i;
  forall i = 0 to (SIZE - 1) {
    a[i] = 1;
  }
}

task spec soma_elementos();
task body soma_elementos() {
  int i;
  forall i = 0 to (SIZE - 1) {
    soma_parcial[get_mi_id()] += a[i];
  }
}

main(argc, argv) int argc; char **argv; {
  int nprocs, k;
  nprocs = (argc > 1) ? atoi(argv[1]) : 4;

  for (k = 0; k < 100; k++) soma_parcial[k] = 0;
  soma = 0;

  create nprocs, init_vetor(); wait_all();

  TIMER_CLEAR; TIMER_START;
  create nprocs, soma_elementos(); wait_all();

  for (k = 0; k < nprocs; k++) soma += soma_parcial[k];
  TIMER_STOP;

  printf("Processadores: %d\n", nprocs);
  printf("Soma = %d (Esperado: %d)\n", soma, SIZE);
  printf("Tempo: %12.7f s\n", TIMER_ELAPSED);
  return 0;
}
```

== Resultado de Execução
#codly(zebra-fill: none)
```saída
Processadores: 4
Soma = 2000 (Esperado: 2000)
Tempo:    0.0001380 s
```

#info(title: [Análise Exercício 1])[
  A redução por microtarefa reduziu o tempo de execução para *0,000138s*, garantindo soma exata de 2000 sem contenção de travas.
]

= Exercício 2: #text(size: 15pt)[Paralelismo Pipeline de 3 Tarefas Sincronizado por Linha]

== Estratégia de Paralelização Pipeline
O Exercício 2 exige a execução concorrente de três tarefas (`tar1`, `tar2`, `tar3`):
- `tar1`: Gera as linhas da matriz $A[2000][2000]$ a partir de $X[2000]$.
- `tar2`: Gera as linhas da matriz $B[2000][2000]$ utilizando $A[i-1][0]$ de cada linha gerada por `tar1`.
- `tar3`: Gera as linhas da matriz $C[2000][2000]$ utilizando $A[i-1][0]$ de cada linha gerada por `tar1`.

Para maximizar a concorrência sem estouro de sincronizações:
- Aloca-se um vetor de eventos compartilhados `shared Event ev[2000]`.
- À medida que `tar1` conclui a linha $i$, dispara `set_ev(&ev[i])`.
- As tarefas `tar2` e `tar3` aguardam a conclusão da linha anterior com `wait_ev(&ev[i-1])` antes de computarem a linha $i$.
- As três tarefas executam concorrentemente em um bloco `cobegin ... also ... coend`.

== Código Desenvolvido (`exercicio2.cpar`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include "mede_time.h"

shared int A[2000][2000], B[2000][2000], C[2000][2000], X[2000];
shared Event ev[2000];

task spec tar1();
task body tar1() {
  int i, j;
  for (j = 0; j < 2000; j++) A[0][j] = X[j];
  set_ev(&ev[0]);

  for (i = 1; i < 2000; i++) {
    A[i][0] = A[i - 1][0] % 1000 + X[i] * 5;
    for (j = 1; j < 2000; j++)
      A[i][j] = A[i][j - 1] % 100 + A[i - 1][j - 1];
    set_ev(&ev[i]);
  }
}

task spec tar2();
task body tar2() {
  int i, j;
  for (j = 0; j < 2000; j++) B[0][j] = j + 3;

  for (i = 1; i < 2000; i++) {
    wait_ev(&ev[i - 1]);
    B[i][0] = B[i - 1][0] % 1000 + A[i - 1][0] * 3;
    for (j = 1; j < 2000; j++)
      B[i][j] = B[i][j - 1] % 100 + B[i - 1][j - 1];
  }
}

task spec tar3();
task body tar3() {
  int i, j;
  for (j = 0; j < 2000; j++) C[0][j] = j + 1;

  for (i = 1; i < 2000; i++) {
    wait_ev(&ev[i - 1]);
    C[i][0] = C[i - 1][0] % 1000 + A[i - 1][0] * 2;
    for (j = 1; j < 2000; j++)
      C[i][j] = C[i][j - 1] % 100 + C[i - 1][j - 1] + 2;
  }
}

main() {
  int i;
  for (i = 0; i < 2000; i++) { X[i] = i + 2; create_ev(&ev[i]); }

  TIMER_CLEAR; TIMER_START;
  cobegin create 1, tar1(); also create 1, tar2(); also create 1, tar3(); coend
  TIMER_STOP;

  for (i = 0; i < 2000; i++) rem_ev(&ev[i]);

  printf("A[0][0]=%d A[0][1999]=%d A[1][0]=%d A[500][0]=%d A[1999][1999]=%d\n",
         A[0][0], A[0][1999], A[1][0], A[500][0], A[1999][1999]);
  printf("B[0][0]=%d B[0][1999]=%d B[1][0]=%d B[500][0]=%d B[1999][1999]=%d\n",
         B[0][0], B[0][1999], B[1][0], B[500][0], B[1999][1999]);
  printf("C[0][0]=%d C[0][1999]=%d C[1][0]=%d C[500][0]=%d C[1999][1999]=%d\n",
         C[0][0], C[0][1999], C[1][0], C[500][0], C[1999][1999]);
  printf("TEMPO PIPELINE: %12.7f s\n", TIMER_ELAPSED);
  return 0;
}
```

== Resultado de Execução
#codly(zebra-fill: none)
```saída
A[0][0]=2 A[0][1999]=2001 A[1][0]=17 A[500][0]=3252 A[1999][1999]=99876
B[0][0]=3 B[0][1999]=2002 B[1][0]=9 B[500][0]=8253 B[1999][1999]=95900
C[0][0]=1 C[0][1999]=2000 C[1][0]=5 C[500][0]=5501 C[1999][1999]=103886
TEMPO PIPELINE:    0.0171800 s
```

#info(title: [Análise Exercício 2])[
  Os valores impressos coincidem exatamente com a versão sequencial de referência (`ex2-seq.c`), confirmando a corretude da sincronização por evento e o paralelismo em pipeline concluído em *0,0171s*.
]

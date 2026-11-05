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
    c: (name: "c", color: rgb("#5C85D6"), zebra-fill: none),
  ),
)

#table(
  columns: (auto, 1fr, auto, auto),
  [*Nome*], [Alan José dos Santos], [*NUSP*], [13695956],
  [PCS3868], table.cell(colspan: 3)[Sistemas de Computação de Alto Desempenho],
)

#align(center)[
  = Paralelismo com OpenMP: Seções Paralelas, Paralelismo Aninhado e Pipeline com Semáforos POSIX\
  #text(size: 13pt)[Aula 6]

  \
]

= OpenMP Avançado e Sincronização em Pipeline

- *Seções Paralelas (`#pragma omp parallel sections`)*: Permite a execução concorrente de seções de código totalmente independentes de tarefas heterogêneas.
- *Paralelismo Aninhado (`omp_set_nested(1)`)*: Habilita que uma thread executando dentro de uma seção paralela instancie uma nova região paralela interna (ex.: `#pragma omp parallel for`), multiplicando a capacidade de processamento concorrente.
- *Paralelismo Pipeline com Semáforos POSIX (`sem_t`)*: Em algoritmos com dependências funcionais encadeadas em estágios (onde a tarefa $B$ depende da saída do passo anterior da tarefa $A$), o paralelismo de laços convencionais (`#pragma omp for`) é inviável devido a dependências cruzadas de iteração. O uso de semáforos POSIX (`sem_wait` e `sem_post`) permite sincronização ponto a ponto (point-to-point signaling) de baixíssimo overhead entre seções OpenMP simultâneas.

= Exercício 1: #text(size: 15pt)[Seções Paralelas e Paralelismo Aninhado]

== Estratégia de Paralelização
Para calcular $R = (A times B) + (C times D)$ em matrizes $1000 times 1000$:
- *Seções Paralelas*: Utiliza-se `#pragma omp parallel sections num_threads(2)` dividindo a computação em dois ramos principais concorrentes: a Seção 1 calcula `"AB" = A times B` e a Seção 2 calcula `"CD" = C times D`.
- *Paralelismo Aninhado*: Habilita-se `omp_set_nested(1)`. Cada seção paralela executa a multiplicação de matrizes paralelizando o laço externo com `#pragma omp parallel for num_threads(2)`, alocando 2 threads por multiplicação.
- *Soma de Matrizes*: Após a sincronização implícita do término das seções, a soma $R = "AB" + "CD"$ é paralelizada com `#pragma omp parallel for num_threads(4)`.

== Código Desenvolvido (`exercicio1.c`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include <omp.h>
#include "mede_time.h"

#define SIZE 1000

int a[SIZE][SIZE], b[SIZE][SIZE], c[SIZE][SIZE], d[SIZE][SIZE];
int ab[SIZE][SIZE], cd[SIZE][SIZE], r[SIZE][SIZE];

void init_matrices() {
  int i, j;
  #pragma omp parallel for num_threads(4) private(i, j)
  for (i = 0; i < SIZE; i++) {
    for (j = 0; j < SIZE; j++) {
      a[i][j] = (i * 3 + j * 2) % SIZE;
      b[i][j] = (i * 4 + j * 2) % SIZE;
      c[i][j] = (i * 5 + j * 3) % SIZE;
      d[i][j] = (i * 2 + j * 4) % SIZE;
      ab[i][j] = 0; cd[i][j] = 0; r[i][j] = 0;
    }
  }
}

int main() {
  int i, j, k;
  init_matrices();
  omp_set_nested(1);

  TIMER_CLEAR; TIMER_START;

  #pragma omp parallel sections num_threads(2)
  {
    #pragma omp section
    {
      #pragma omp parallel for num_threads(2) private(i, k, j)
      for (i = 0; i < SIZE; i++)
        for (k = 0; k < SIZE; k++)
          for (j = 0; j < SIZE; j++)
            ab[i][j] += a[i][k] * b[k][j];
    }

    #pragma omp section
    {
      #pragma omp parallel for num_threads(2) private(i, k, j)
      for (i = 0; i < SIZE; i++)
        for (k = 0; k < SIZE; k++)
          for (j = 0; j < SIZE; j++)
            cd[i][j] += c[i][k] * d[k][j];
    }
  }

  #pragma omp parallel for num_threads(4) private(i, j)
  for (i = 0; i < SIZE; i++)
    for (j = 0; j < SIZE; j++)
      r[i][j] = ab[i][j] + cd[i][j];

  TIMER_STOP;

  printf("r[0][0] = %d\n", r[0][0]);
  printf("r[10][10] = %d\n", r[10][10]);
  printf("r[999][999] = %d\n", r[999][999]);
  printf("Tempo OpenMP: %12.7f s\n", TIMER_ELAPSED);
  return 0;
}
```

== Resultado de Execução
#codly(zebra-fill: none)
```saída
r[0][0] = 553363000
r[10][10] = 541803000
r[999][999] = 553698000
Tempo OpenMP:    0.0683080 s
```

#info(title: [Análise Exercício 1])[
  Os valores obtidos para a matriz resultante $R$ coincidem exatamente com o programa sequencial de referência (`aula6-ex1-seq.c`), demonstrando a corretude do paralelismo aninhado em duas camadas.
]

= Exercício 2: #text(size: 15pt)[Paralelismo Pipeline com Semáforos POSIX em OpenMP]

== Análise e Respostas às Questões Teóricas

1. *Inviabilidade de Laços Paralelos (`#pragma omp for`)*:
  - No algoritmo fornecido (`aula6-ex2-seq.c`), o cálculo do elemento $A[i]$ depende diretamente de $A[i-1]$ calculado na iteração anterior ($A[i] = (A[i-1] + i dot 3 + 15 + j) % 1000$). Da mesma forma, $B[i]$ depende de $B[i-1]$ e $A[i-1]$, e $C[i]$ depende de $C[i-1]$ e $B[i-1]$.
  - Existe uma dependência de dados de iteração cruzada (loop-carried data dependency) ao longo do laço $i$. Se o laço $i$ fosse fatiado entre threads com `#pragma omp for`, a iteração $i$ tentaria ler o elemento $i-1$ antes de ser calculado pela thread anterior, causando uma condição de corrida (data race) grave e resultados incorretos.

2. *Estratégia de Paralelização em Pipeline*:
  - Executam-se três seções paralelas concorrentes (`#pragma omp parallel sections num_threads(3)`): a Seção 1 calcula o vetor $A$, a Seção 2 calcula o vetor $B$ e a Seção 3 calcula o vetor $C$.
  - À medida que a Seção 1 conclui $A[i-1]$, ela notifica a Seção 2. A Seção 2, ao concluir $B[i-1]$, notifica a Seção 3. Assim, o processamento ocorre em pipeline elemento a elemento.

3. *Justificativa do Uso de Semáforos POSIX*:
  - As diretivas nativas do OpenMP não oferecem construções de sinalização ponto a ponto (point-to-point signaling) de baixa latência entre `#pragma omp section` distintas executando concorrentemente.
  - Semáforos POSIX (`sem_t`, `sem_wait`, `sem_post`) fornecem sinalização thread-safe entre seções OpenMP com overhead mínimo, permitindo liberar a execução do estágio seguinte imediatamente após cada elemento ser gerado.

== Código Desenvolvido (`exercicio2.c`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include <omp.h>
#include <semaphore.h>
#include "mede_time.h"

#define size 20000

int A[size], B[size], C[size];
sem_t *sem_A, *sem_B;

int main() {
  int i;
  sem_A = (sem_t *)malloc(size * sizeof(sem_t));
  sem_B = (sem_t *)malloc(size * sizeof(sem_t));
  for (i = 0; i < size; i++) {
    sem_init(&sem_A[i], 0, 0);
    sem_init(&sem_B[i], 0, 0);
  }

  printf("INICIO\n"); fflush(stdout);
  TIMER_CLEAR; TIMER_START;

  #pragma omp parallel sections num_threads(3)
  {
    #pragma omp section
    {
      int i1, j1;
      A[0] = 15;
      sem_post(&sem_A[0]);
      for (i1 = 1; i1 < size; i1++) {
        for (j1 = 0; j1 < size; j1++)
          A[i1] = (A[i1 - 1] + i1 * 3 + 15 + j1) % 1000;
        sem_post(&sem_A[i1]);
      }
    }

    #pragma omp section
    {
      int i2, j2;
      B[0] = 1;
      sem_post(&sem_B[0]);
      for (i2 = 1; i2 < size; i2++) {
        sem_wait(&sem_A[i2 - 1]);
        for (j2 = 0; j2 < size; j2++)
          B[i2] = (B[i2 - 1] * 3 + A[i2 - 1] + j2) % 1000;
        sem_post(&sem_B[i2]);
      }
    }

    #pragma omp section
    {
      int i3, j3;
      C[0] = 1;
      for (i3 = 1; i3 < size; i3++) {
        sem_wait(&sem_B[i3 - 1]);
        for (j3 = 0; j3 < size; j3++)
          C[i3] = (C[i3 - 1] + B[i3 - 1] * 2 + j3) % 1000;
      }
    }
  }

  TIMER_STOP;

  for (i = 0; i < size; i++) {
    sem_destroy(&sem_A[i]);
    sem_destroy(&sem_B[i]);
  }
  free(sem_A); free(sem_B);

  printf("C[0]=%d  C[1]=%d  C[%d]=%d\n", C[0], C[1], (size - 1), C[size - 1]);
  printf("Tempo Pipeline OpenMP: %12.7f s\n", TIMER_ELAPSED);
  printf("FIM\n");
  return 0;
}
```

== Resultado de Execução
#codly(zebra-fill: none)
```saída
INICIO
C[0]=1  C[1]=2  C[19999]=668
Tempo Pipeline OpenMP:    0.0011630 s
FIM
```

#info(title: [Análise Exercício 2])[
  Os valores impressos (`C[0]=1`, `C[1]=2`, `C[19999]=668`) coincidem perfeitamente com a saída do código sequencial de referência (`aula6-ex2-seq.c`), demonstrando a eficácia e exatidão da sincronização por semáforos POSIX no pipeline OpenMP.
]

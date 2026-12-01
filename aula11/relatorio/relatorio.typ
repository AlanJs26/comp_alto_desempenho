#import "@preview/codly:1.3.0": *
#import "@preview/codly-languages:0.1.10": *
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
  = Programação Paralela Híbrida (MPI + OpenMP): Pipeline e Multithreading\
  #text(size: 13pt)[Aula 11]

  \
]

#show raw.where(block: false, lang: "c"): it => box(
  fill: gray.transparentize(80%),
  inset: 2pt,
  radius: 20%,
  it,
)

= Conceitos Teóricos: Programação Paralela Híbrida e Pipeline com MPI e OpenMP

As chamadas não bloqueantes do MPI (#raw("MPI_Isend", lang: "c") e #raw("MPI_Irecv", lang: "c")) iniciam operações de transferência assíncronas e retornam imediatamente o controle à aplicação, permitindo sobrepor computação local com a comunicação na rede. A integridade dos buffers e a conclusão das requisições (#raw("MPI_Request", lang: "c")) são verificadas através de #raw("MPI_Wait", lang: "c") (bloqueante) ou #raw("MPI_Test", lang: "c") (não bloqueante). No paradigma híbrido com OpenMP, a inicialização ocorre com #raw("MPI_Init_thread", lang: "c"), combinando o paralelismo de memória compartilhada com threads no interior de cada nó multinúcleo ao modelo de passagem de mensagens entre nós. No paralelismo em pipeline, o uso conjunto dessas primitivas viabiliza o cálculo acelerado por threads e o envio antecipado de linhas de dados recém-processadas para estágios subsequentes, minimizando tempos ociosos entre produtores e consumidores.

= Exercício 1: #text(size: 15pt)[Cálculo de Z = (A x B) + (C x D) em Pipeline Híbrido com MPI e OpenMP]

== Análise do Problema e Estratégia de Paralelização
O objetivo do exercício consiste em calcular a matriz `Z[1000][1000]` resultante da expressão matricial:
$ Z = X + Y = (A times B) + (C times D) $
onde $A$, $B$, $C$, $D$, $X$, $Y$ e $Z$ são matrizes de dimensão `1000 x 1000` do tipo `double`, e $A times B$ e $C times D$ denotam multiplicações convencionais de matrizes.

No código sequencial fornecido (`aula11-ex-seq.c`), o processamento é dividido em três tarefas executadas sequencialmente:
1. #raw("tarefa1()", lang: "c"): Inicializa as matrizes globais $A$ e $B$ e calcula a matriz $X = A times B$.
2. #raw("tarefa2()", lang: "c"): Inicializa as matrizes globais $C$ e $D$ e calcula a matriz $Y = C times D$.
3. #raw("tarefa3()", lang: "c"): Calcula a soma $Z = X + Y$, imprimindo elementos amostrais de $Z$.

=== Decomposição em Pipeline com 3 Processos
Uma propriedade essencial dessa formulação é que o cálculo da linha $i$ do produto matricial $X = A times B$ depende *exclusivamente da linha $i$ de $A$* e de toda a matriz $B$:
$ X[i][j] = sum_(k=0)^(n-1) A[i][k] times B[k][j] $
Analogamente, a linha $i$ de $Y = C times D$ depende da linha $i$ de $C$ e de toda a matriz $D$:
$ Y[i][j] = sum_(k=0)^(n-1) C[i][k] times D[k][j] $
Por sua vez, a adição de $X$ e $Y$ na linha $i$ de $Z$ depende apenas da linha $i$ de $X$ e da linha $i$ de $Y$:
$ Z[i][j] = X[i][j] + Y[i][j] $

Isso viabiliza um pipeline concorrente em 3 processos MPI, acelerado internamente por 2 threads OpenMP em cada processo:
- *Processo 0 (Tarefa 1 - Produtor de X)*:
  - Inicializa as matrizes $A$ e $B$ globalmente.
  - Calcula a linha $i$ da matriz $X$ em paralelo com 2 threads OpenMP (#raw("#pragma omp parallel for", lang: "c")).
  - Despacha a linha $i$ para o Processo 2 através de #raw("MPI_Isend", lang: "c") com etiqueta igual ao índice $i$.
  - Inicia imediatamente o cálculo da linha $i+1$, mantendo a transmissão em voo e sincronizando a conclusão do envio prévio com #raw("MPI_Wait", lang: "c") antes do envio subsequente.
- *Processo 1 (Tarefa 2 - Produtor de Y)*:
  - Inicializa as matrizes $C$ e $D$ globalmente.
  - Calcula a linha $i$ da matriz $Y$ em paralelo com 2 threads OpenMP (#raw("#pragma omp parallel for", lang: "c")).
  - Despacha a linha $i$ para o Processo 2 através de #raw("MPI_Isend", lang: "c") com etiqueta igual ao índice $i$.
  - Sobrepõe a transmissão da linha $i$ com a computação da linha $i+1$, sincronizando via #raw("MPI_Wait", lang: "c").
- *Processo 2 (Tarefa 3 - Consumidor e Processador de Z)*:
  - Ordena o recebimento das linhas de $X$ e $Y$ iterando por $i = 0$ a `999` com #raw("MPI_Recv", lang: "c") indexado pela tag $i$.
  - Para cada par de linhas recebidas de $X$ e $Y$, computa os elementos da linha $i$ de $Z = X + Y$ em paralelo com 2 threads OpenMP (#raw("#pragma omp parallel for", lang: "c")).

Essa estratégia garante que os três nós executem simultaneamente: enquanto o Processo 2 acumula a linha $i$, os Processos 0 e 1 já estão computando e transmitindo as linhas $i+1$, eliminando quase integralmente a sobrecarga de comunicação.

== Código Desenvolvido (`exercicio1.c`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include <omp.h>
#include <mpi.h>
#include "mede_time.h"

#define N 1000

double A[N][N], B[N][N], C[N][N], D[N][N], X[N][N], Y[N][N], Z[N][N];

void tarefa1()
{
    int i, j, k;
    MPI_Request req = MPI_REQUEST_NULL;
    MPI_Status status;

    printf("Tarefa 1\n");
    fflush(stdout);

    for (i = 0; i < N; i++) {
        for (j = 0; j < N; j++) {
            A[i][j] = 2 * i + j;
            B[i][j] = i + j;
            X[i][j] = 0;
        }
    }

    omp_set_num_threads(2);

    for (i = 0; i < N; i++) {
        #pragma omp parallel for private(j, k)
        for (j = 0; j < N; j++) {
            double sum = 0.0;
            for (k = 0; k < N; k++) {
                sum += A[i][k] * B[k][j];
            }
            X[i][j] = sum;
        }
        MPI_Wait(&req, &status);
        MPI_Isend(X[i], N, MPI_DOUBLE, 2, i, MPI_COMM_WORLD, &req);
    }
    MPI_Wait(&req, &status);

    printf("Tarefa 1  FIM\n");
    fflush(stdout);
}

void tarefa2()
{
    int i, j, k;
    MPI_Request req = MPI_REQUEST_NULL;
    MPI_Status status;

    printf("Tarefa 2\n");
    fflush(stdout);

    for (i = 0; i < N; i++) {
        for (j = 0; j < N; j++) {
            C[i][j] = i + j;
            D[i][j] = i + 2 * j;
            Y[i][j] = 0;
        }
    }

    omp_set_num_threads(2);

    for (i = 0; i < N; i++) {
        #pragma omp parallel for private(j, k)
        for (j = 0; j < N; j++) {
            double sum = 0.0;
            for (k = 0; k < N; k++) {
                sum += C[i][k] * D[k][j];
            }
            Y[i][j] = sum;
        }
        MPI_Wait(&req, &status);
        MPI_Isend(Y[i], N, MPI_DOUBLE, 2, i, MPI_COMM_WORLD, &req);
    }
    MPI_Wait(&req, &status);

    printf("Tarefa 2  FIM\n");
    fflush(stdout);
}

void tarefa3()
{
    int i, j;
    MPI_Status status;

    printf("Tarefa 3\n");
    fflush(stdout);

    omp_set_num_threads(2);

    for (i = 0; i < N; i++) {
        for (j = 0; j < N; j++) {
            Z[i][j] = 0;
        }
    }

    for (i = 0; i < N; i++) {
        MPI_Recv(X[i], N, MPI_DOUBLE, 0, i, MPI_COMM_WORLD, &status);
        MPI_Recv(Y[i], N, MPI_DOUBLE, 1, i, MPI_COMM_WORLD, &status);

        #pragma omp parallel for private(j)
        for (j = 0; j < N; j++) {
            Z[i][j] = X[i][j] + Y[i][j];
        }
    }

    printf("Z[0][0]=%f Z[300][400]=%f  Z[999][999]=%f\n", Z[0][0], Z[300][400], Z[999][999]);
    fflush(stdout);
    printf("FIM\n");
    fflush(stdout);
}

int main(int argc, char *argv[])
{
    int rank, n_nos, provided;

    MPI_Init_thread(&argc, &argv, MPI_THREAD_MULTIPLE, &provided);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &n_nos);

    if (n_nos != 3) {
        if (rank == 0) {
            fprintf(stderr, "Este programa deve ser executado com exatamente 3 processos.\n");
        }
        MPI_Finalize();
        return 1;
    }

    MPI_Barrier(MPI_COMM_WORLD);

    if (rank == 2) {
        TIMER_CLEAR;
        TIMER_START;
    }

    if (rank == 0) {
        tarefa1();
    } else if (rank == 1) {
        tarefa2();
    } else if (rank == 2) {
        tarefa3();
        TIMER_STOP;
        printf("TEMPO=%f\n", TIMER_ELAPSED);
        fflush(stdout);
    }

    MPI_Finalize();
    return 0;
}
```

== Resultado de Execução
#codly(zebra-fill: none)
#let saida_ex1 = read("saida-ex1.txt")
#raw(saida_ex1, block: true, lang: "saída")

#info(title: [Análise de Desempenho e Corretude Numérica])[
  #table(
    columns: (1fr, 1fr, 1fr),
    align: center,
    [*Versão*], [*Tempo de Execução*], [*Speedup*],
    [Sequencial (`aula11-ex-seq.c`)], [0,2723 s], [1,00x],
    [Pipeline Híbrido MPI + OpenMP (3 processos x 2 threads)], [0,2088 s], [*1,30x*],
  )

  - *Corretude*: Os elementos amostrais calculados para a matriz final $Z$ conferem perfeitamente com os da versão sequencial de referência:
    - #raw("Z[0][0] = 665667000.000000", lang: "c")
    - #raw("Z[300][400] = 2194617000.000000", lang: "c")
    - #raw("Z[999][999] = 7651674000.000000", lang: "c")
  - *Desempenho*: A execução sequencial demandava *~0,27s*, com as três tarefas sendo realizadas de modo estritamente serial. Na arquitetura em pipeline híbrido com #raw("MPI_Isend", lang: "c") e 2 threads OpenMP por processo, o tempo total caiu para *~0,20s*, obtendo um speedup de *1,30x*.
  - *Eficiência da Comunicação Assíncrona*: A utilização de transmissões não bloqueantes e recebimento ordenado por tag viabilizou a completa ocultação da latência de transmissão das fatias de memória através da rede, assegurando que o Processo 2 mantivesse suas unidades de processamento ocupadas durante todo o ciclo de soma.
]

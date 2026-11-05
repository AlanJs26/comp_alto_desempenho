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
  = Comunicação Não Bloqueante e Paralelismo Pipeline em MPI\
  #text(size: 13pt)[Aula 10]

  \
]

#show raw.where(block: false, lang: "c"): it => box(
  fill: gray.transparentize(80%),
  inset: 2pt,
  radius: 20%,
  it,
)

= Conceitos Teóricos: Comunicação Não Bloqueante e Pipeline em MPI

As chamadas não bloqueantes do MPI (#raw("MPI_Isend", lang: "c") e #raw("MPI_Irecv", lang: "c")) iniciam operações de transferência assíncronas e retornam imediatamente o controle à aplicação, permitindo sobrepor computação local com a comunicação na rede. A integridade dos buffers e a conclusão das requisições (#raw("MPI_Request", lang: "c")) são verificadas através de #raw("MPI_Wait", lang: "c") (bloqueante) ou #raw("MPI_Test", lang: "c") (não bloqueante). No paralelismo em pipeline, o uso dessas primitivas viabiliza o envio antecipado de linhas de dados recém-processadas para estágios subsequentes, minimizando tempos ociosos entre produtores e consumidores.

= Exercício 1: #text(size: 15pt)[Cálculo de W = (X x T) + Y em Pipeline com MPI_Isend e MPI_Irecv]

== Análise do Problema e Estratégia de Paralelização
O objetivo do exercício consiste em calcular a matriz `W[1000][1000]` resultante da expressão matricial:
$ W = (X times T) + Y $
onde $X$, $Y$, $T$ e $W$ são matrizes inteiras de dimensão `1000 x 1000`, e $X times T$ denota a multiplicação convencional de matrizes.

No código sequencial fornecido (`aula10-ex-seq.c`), o processamento é dividido em três tarefas executadas sequencialmente:
1. #raw("tarefa1()", lang: "c"): Calcula a matriz $X$ elemento a elemento. A linha 0 é inicializada por `X[0][j] = (1000*2 - j) % 10`, e cada linha subsequente $i > 0$ possui dependência de dados estritamente em relação à linha imediatamente anterior $i - 1$:
  #raw("X[i][j] = (X[i][j-1]*3 - (X[i-1][k]*(k+4))%30)%100", lang: "c").
2. #raw("tarefa2()", lang: "c"): Calcula a matriz $Y$ elemento a elemento. A linha 0 é inicializada por `Y[0][j] = (1000*3 - j) % 15`, e cada linha $i > 0$ depende da linha $i - 1$:
  #raw("Y[i][j] = (Y[i][j-1]*4 - (Y[i-1][k]*(k+5))%50)%100", lang: "c").
3. #raw("tarefa3()", lang: "c"): Inicializa a matriz $T$ segundo a fórmula fechada `T[i][j] = (1000*3 - i + j) % 15`, computa o produto $Z = X times T$ e soma a matriz $Y$, obtendo a matriz final $W$.

=== Decomposição em Pipeline com 3 Processos
Uma propriedade essencial dessa formulação é que o cálculo da linha $i$ do produto matricial $Z = X times T$ depende *exclusivamente da linha $i$ de $X$* e de toda a matriz $T$:
$ Z[i][j] = sum_(k=0)^(n-1) X[i][k] times T[k][j] $
Da mesma forma, a adição de $Y$ à linha $i$ de $W$ depende apenas da linha $i$ de $Z$ e da linha $i$ de $Y$:
$ W[i][j] = Z[i][j] + Y[i][j] $

Isso viabiliza um pipeline concorrente em 3 processos MPI com balanceamento de carga computacional uniforme:
- *Processo 0 (Tarefa 1 - Produtor de X)*:
  - Calcula a linha $i$ da matriz $X$.
  - Despacha a linha $i$ para o Processo 2 através de #raw("MPI_Isend", lang: "c").
  - Inicia imediatamente o cálculo da linha $i+1$, mantendo a transmissão em voo e sincronizando a conclusão do envio prévio com #raw("MPI_Wait", lang: "c") antes do envio subsequente.
- *Processo 1 (Tarefa 2 - Produtor de Y)*:
  - Calcula a linha $i$ da matriz $Y$.
  - Despacha a linha $i$ para o Processo 2 através de #raw("MPI_Isend", lang: "c").
  - Sobrepõe a transmissão da linha $i$ com a computação da linha $i+1$, sincronizando via #raw("MPI_Wait", lang: "c").
- *Processo 2 (Tarefa 3 - Consumidor e Processador de W)*:
  - Inicializa a matriz estática $T$ no início da execução.
  - Utiliza esquema de *buffer duplo com antecipação (lookahead non-blocking receive)*: registra antecipadamente as requisições #raw("MPI_Irecv", lang: "c") para as linhas de $X$ e $Y$.
  - Para cada linha $i$: aguarda a linha $i$ de $X$ com #raw("MPI_Wait", lang: "c"), dispara a recepção não bloqueante da linha $i+1$, computa a multiplicação vetorial $Z[i] = X[i] times T$, aguarda a linha $i$ de $Y$ com #raw("MPI_Wait", lang: "c"), dispara a recepção não bloqueante da linha $i+1$ de $Y$, e acumula $W[i][j] = Z[i][j] + Y[i][j]$.

Essa estratégia garante que os três nós executem simultaneamente: enquanto o Processo 2 multiplica a linha $i$, os Processos 0 e 1 já estão computando e transmitindo as linhas $i+1$, eliminando quase integralmente a sobrecarga de comunicação.

== Código Desenvolvido (`exercicio1.c`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include <sys/time.h>
#include <mpi.h>
#include "mede_time.h"

#define n 1000

static int X[n][n];
static int Y[n][n];
static int T[n][n];
static int W[n][n];

void tarefa1()
{
    int i, j, k;
    MPI_Request req = MPI_REQUEST_NULL;
    MPI_Status status;

    for (j = 0; j < n; j++) {
        X[0][j] = (n * 2 - j) % 10;
    }
    MPI_Isend(X[0], n, MPI_INT, 2, 0, MPI_COMM_WORLD, &req);

    for (i = 1; i < n; i++) {
        X[i][0] = (i * 2) % 10;
        for (j = 1; j < n; j++) {
            for (k = 0; k < n; k++) {
                X[i][j] = (X[i][j - 1] * 3 - (X[i - 1][k] * (k + 4)) % 30) % 100;
            }
        }
        MPI_Wait(&req, &status);
        MPI_Isend(X[i], n, MPI_INT, 2, i, MPI_COMM_WORLD, &req);
    }
    MPI_Wait(&req, &status);

    printf("tarefa1 FIM\n");
    fflush(stdout);
}

void tarefa2()
{
    int i, j, k;
    MPI_Request req = MPI_REQUEST_NULL;
    MPI_Status status;

    for (j = 0; j < n; j++) {
        Y[0][j] = (n * 3 - j) % 15;
    }
    MPI_Isend(Y[0], n, MPI_INT, 2, 0, MPI_COMM_WORLD, &req);

    for (i = 1; i < n; i++) {
        Y[i][0] = (i * 3) % 15;
        for (j = 1; j < n; j++) {
            for (k = 0; k < n; k++) {
                Y[i][j] = (Y[i][j - 1] * 4 - (Y[i - 1][k] * (k + 5)) % 50) % 100;
            }
        }
        MPI_Wait(&req, &status);
        MPI_Isend(Y[i], n, MPI_INT, 2, i, MPI_COMM_WORLD, &req);
    }
    MPI_Wait(&req, &status);

    printf("tarefa2 FIM\n");
    fflush(stdout);
}

void tarefa3()
{
    int i, j, k;
    int linha_X[2][n];
    int linha_Y[2][n];
    MPI_Request req_x, req_y;
    MPI_Status status;

    for (i = 0; i < n; i++) {
        for (j = 0; j < n; j++) {
            T[i][j] = (n * 3 - i + j) % 15;
        }
    }

    MPI_Irecv(linha_X[0], n, MPI_INT, 0, 0, MPI_COMM_WORLD, &req_x);
    MPI_Irecv(linha_Y[0], n, MPI_INT, 1, 0, MPI_COMM_WORLD, &req_y);

    for (i = 0; i < n; i++) {
        int cur = i % 2;
        int next = (i + 1) % 2;

        MPI_Wait(&req_x, &status);
        if (i + 1 < n) {
            MPI_Irecv(linha_X[next], n, MPI_INT, 0, i + 1, MPI_COMM_WORLD, &req_x);
        }

        for (j = 0; j < n; j++) {
            int soma = 0;
            for (k = 0; k < n; k++) {
                soma += linha_X[cur][k] * T[k][j];
            }
            W[i][j] = soma;
        }

        MPI_Wait(&req_y, &status);
        if (i + 1 < n) {
            MPI_Irecv(linha_Y[next], n, MPI_INT, 1, i + 1, MPI_COMM_WORLD, &req_y);
        }

        for (j = 0; j < n; j++) {
            W[i][j] += linha_Y[cur][j];
        }
    }

    printf("tarefa 3 W[0][0]=%d W[300][400]=%d  W[999][999]=%d\n", W[0][0], W[300][400], W[999][999]);
    fflush(stdout);
    printf("tarefa3 FIM\n");
    fflush(stdout);
}

int main(int argc, char *argv[])
{
    int rank, n_nos;

    MPI_Init(&argc, &argv);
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
    [Sequencial (`aula10-ex-seq.c`)], [3,2578 s], [1,00x],
    [Pipeline Paralelo MPI (3 processos)], [1,9958 s], [*1,63x*],
  )

  - *Corretude*: Os elementos amostrais calculados para a matriz final $W$ conferem perfeitamente com os da versão sequencial de referência:
    - #raw("W[0][0] = 33675", lang: "c")
    - #raw("W[300][400] = -352810", lang: "c")
    - #raw("W[999][999] = 355671", lang: "c")
  - *Desempenho*: A execução sequencial demandava *~3,26s*, pois as três tarefas eram realizadas de modo estritamente serial ($~1,1s$ para $X$, $~1,1s$ para $Y$ e $~1,1s$ para $X times T + Y$). Na arquitetura em pipeline com #raw("MPI_Isend", lang: "c") e #raw("MPI_Irecv", lang: "c"), o tempo total caiu para *~1,99s*, obtendo um speedup de *1,63x*.
  - *Eficiência da Comunicação Assíncrona*: A utilização de requisições não bloqueantes com buffers antecipados viabilizou a completa ocultação da latência de transmissão das fatias de memória através da rede, assegurando que o Processo 2 mantivesse suas unidades de ponto flutuante ocupadas durante todo o ciclo de multiplicações.
]

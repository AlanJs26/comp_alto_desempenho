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
  = Comunicação Coletiva e Envio com Buffer em MPI\
  #text(size: 13pt)[Aula 9]

  \
]

#show raw.where(block: false, lang: "c"): it => box(
  fill: gray.transparentize(80%),
  inset: 2pt,
  radius: 20%,
  it,
)

= Conceitos Teóricos: Envio com Buffer e Comunicação Coletiva em MPI

Na programação distribuída com MPI, além do envio ponto a ponto padrão, destacam-se modalidades avançadas de transmissão e rotinas coletivas otimizadas para coordenação em grupo:

- *Envio Bloqueante com Buffer do Usuário (#raw("MPI_Bsend", lang: "c"))*:
  - Diferente do #raw("MPI_Send", lang: "c") tradicional, no qual a chamada pode bloquear aguardando buffers internos do sistema operacional ou a prontidão do receptor, o #raw("MPI_Bsend", lang: "c") copia a mensagem diretamente para uma área de memória previamente alocada pelo usuário e retorna imediatamente.
  - O gerenciamento desse espaço é feito com #raw("MPI_Buffer_attach(buf, size)", lang: "c") e desvinculado com #raw("MPI_Buffer_detach(&buf, &size)", lang: "c"). A dimensão do buffer deve acomodar os dados transmitidos acrescidos da constante #raw("MPI_BSEND_OVERHEAD", lang: "c") para cada mensagem empacotada.
  - A desvinculação com #raw("MPI_Buffer_detach", lang: "c") atua como uma barreira de esvaziamento local, garantindo que todas as mensagens pendentes no buffer tenham sido enviadas pela rede antes da liberação da memória.
- *Processamento em Pipeline (Pipeline Concorrente)*:
  - Permite a sobreposição temporal entre estágios de produção e consumo. Ao transmitir cada linha assim que é computada, o nó consumidor inicia a computação combinada sem precisar aguardar a conclusão completa de matrizes de grandes dimensões.
- *Comunicação Coletiva*:
  - Todas as rotinas de comunicação coletiva envolvem todos os processos pertencentes a um comunicador (como #raw("MPI_COMM_WORLD", lang: "c")) e dispensam o uso de identificadores de etiqueta (tags).
  - *Broadcast (#raw("MPI_Bcast", lang: "c"))*: Transmite um mesmo dado de um processo raiz (root) para todos os outros nós do comunicador (padrão um-para-todos).
  - *Scatter (#raw("MPI_Scatter", lang: "c"))*: Divide um vetor ou matriz localizada no nó raiz em blocos iguais e contíguos, distribuindo uma fatia exclusiva para cada processo (padrão um-para-todos particionado).
  - *Gather (#raw("MPI_Gather", lang: "c"))*: Coleta blocos de dados de cada nó e os concatena sequencialmente no buffer receptor do processo raiz (padrão todos-para-um).
  - *Reduce (#raw("MPI_Reduce", lang: "c"))*: Coleta dados de todos os nós, aplica uma operação de redução associativa e comutativa (como #raw("MPI_SUM", lang: "c") ou #raw("MPI_MAX", lang: "c")) e entrega o resultado final no processo raiz.

= Exercício 1: #text(size: 15pt)[Pipeline de Processamento com MPI_Bsend]

== Análise do Problema e Estratégia de Paralelização
O problema propõe paralelizar em pipeline a geração e soma de matrizes quadradas `1000 x 1000`:
- *Tarefa 1 (#raw("rank == 0", lang: "c"))*: Gera a matriz $X$, enviando cada linha calculada para a tarefa 4 via #raw("MPI_Bsend", lang: "c").
- *Tarefa 2 (#raw("rank == 1", lang: "c"))*: Gera a matriz $Y$, enviando cada linha calculada para a tarefa 4 via #raw("MPI_Bsend", lang: "c").
- *Tarefa 3 (#raw("rank == 2", lang: "c"))*: Gera a matriz $Z$, enviando cada linha calculada para a tarefa 4 via #raw("MPI_Bsend", lang: "c").
- *Tarefa 4 (#raw("rank == 3", lang: "c"))*: Recebe as linhas $i$ de $X$, $Y$ e $Z$ e acumula $W[i][j] = X[i][j] + Y[i][j] + Z[i][j]$ para $i$ de `0` a `999`.

Para viabilizar o envio bufferizado em pipeline:
1. Cada tarefa produtora (ranks 0, 1 e 2) anexa um buffer de memória de tamanho suficiente para armazenar as linhas enviadas mais o overhead do MPI:
  #raw("size = n * (n * sizeof(int) + MPI_BSEND_OVERHEAD) + 1024", lang: "c").
2. À medida que uma linha $i$ é calculada, ela é despachada imediatamente com #raw("MPI_Bsend(..., 3, i, MPI_COMM_WORLD)", lang: "c"), com a etiqueta correspondente ao índice $i$.
3. A tarefa 4 consome sincronamente a linha $i$ de cada remetente com #raw("MPI_Recv", lang: "c") e efetua a soma pontual de $W$, sobrepondo a computação de $W[i]$ com a produção de linhas $i+1, i+2, dots$ nos demais nós.

== Código Desenvolvido (`exercicio1.c`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include <sys/time.h>
#include <mpi.h>
#include "mede_time.h"

#define n 1000

static int X[n][n], Y[n][n], Z[n][n], W[n][n];

void tarefa1()
{
    int i, j, k;
    int bsize = n * (n * sizeof(int) + MPI_BSEND_OVERHEAD) + 1024;
    char *buf = (char *)malloc(bsize);
    MPI_Buffer_attach(buf, bsize);

    for (j = 0; j < n; j++) {
        X[0][j] = (n * 2 - j) % 10;
    }
    MPI_Bsend(X[0], n, MPI_INT, 3, 0, MPI_COMM_WORLD);

    for (i = 1; i < n; i++) {
        X[i][0] = (i * 2) % 10;
        for (j = 1; j < n; j++) {
            for (k = 0; k < n; k++) {
                X[i][j] = X[i][j - 1] * 3 - (X[i - 1][k] * (k + 4)) % 30;
            }
        }
        MPI_Bsend(X[i], n, MPI_INT, 3, i, MPI_COMM_WORLD);
    }

    printf("tarefa1 FIM\n");
    fflush(stdout);

    MPI_Buffer_detach(&buf, &bsize);
    free(buf);
}

void tarefa2()
{
    int i, j, k;
    int bsize = n * (n * sizeof(int) + MPI_BSEND_OVERHEAD) + 1024;
    char *buf = (char *)malloc(bsize);
    MPI_Buffer_attach(buf, bsize);

    for (j = 0; j < n; j++) {
        Y[0][j] = (n * 3 - j) % 15;
    }
    MPI_Bsend(Y[0], n, MPI_INT, 3, 0, MPI_COMM_WORLD);

    for (i = 1; i < n; i++) {
        for (j = 1; j < n; j++) {
            for (k = 0; k < n; k++) {
                Y[i][j] = Y[i][j - 1] * 4 - (Y[i - 1][k] * (k + 5)) % 50;
            }
        }
        MPI_Bsend(Y[i], n, MPI_INT, 3, i, MPI_COMM_WORLD);
    }

    printf("tarefa2 FIM\n");
    fflush(stdout);

    MPI_Buffer_detach(&buf, &bsize);
    free(buf);
}

void tarefa3()
{
    int i, j, k;
    int bsize = n * (n * sizeof(int) + MPI_BSEND_OVERHEAD) + 1024;
    char *buf = (char *)malloc(bsize);
    MPI_Buffer_attach(buf, bsize);

    for (j = 0; j < n; j++) {
        Z[0][j] = (n * 2 + j) % 20;
    }
    MPI_Bsend(Z[0], n, MPI_INT, 3, 0, MPI_COMM_WORLD);

    for (i = 1; i < n; i++) {
        for (j = 1; j < n; j++) {
            for (k = 0; k < n; k++) {
                Z[i][j] = Z[i][j - 1] * 2 - (Z[i - 1][k] * (k + 3)) % 40;
            }
        }
        MPI_Bsend(Z[i], n, MPI_INT, 3, i, MPI_COMM_WORLD);
    }

    printf("tarefa3 FIM\n");
    fflush(stdout);

    MPI_Buffer_detach(&buf, &bsize);
    free(buf);
}

void tarefa4()
{
    int i, j;
    int linha_X[n], linha_Y[n], linha_Z[n];
    MPI_Status status;

    for (i = 0; i < n; i++) {
        MPI_Recv(linha_X, n, MPI_INT, 0, i, MPI_COMM_WORLD, &status);
        MPI_Recv(linha_Y, n, MPI_INT, 1, i, MPI_COMM_WORLD, &status);
        MPI_Recv(linha_Z, n, MPI_INT, 2, i, MPI_COMM_WORLD, &status);

        for (j = 0; j < n; j++) {
            W[i][j] = linha_X[j] + linha_Y[j] + linha_Z[j];
        }
    }

    printf("tarefa4 W[0][0]=%d W[300][400]=%d  W[999][999]=%d\n", W[0][0], W[300][400], W[999][999]);
    fflush(stdout);
    printf("tarefa4 FIM\n");
    fflush(stdout);
}

int main(int argc, char *argv[])
{
    int rank, n_nos;

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &n_nos);

    MPI_Barrier(MPI_COMM_WORLD);

    if (rank == 3) {
        TIMER_CLEAR;
        TIMER_START;
    }

    if (rank == 0) {
        tarefa1();
    } else if (rank == 1) {
        tarefa2();
    } else if (rank == 2) {
        tarefa3();
    } else if (rank == 3) {
        tarefa4();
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

#info(title: [Análise Exercício 1])[
  #table(
    columns: (1fr, 1fr, 1fr),
    align: center,
    [*Versão*], [*Tempo de Execução*], [*Speedup*],
    [Sequencial (`mpi-pipe-seq.c`)], [2,6553 s], [1,00x],
    [Pipeline MPI (4 processos com `MPI_Bsend`)], [1,1502 s], [*2,31x*],
  )

  Os valores conferidos na matriz resultante (#raw("W[0][0] = 0", lang: "c"), #raw("W[300][400] = -664486328", lang: "c") e #raw("W[999][999] = 1060209405", lang: "c")) são rigorosamente idênticos aos obtidos na execução sequencial. O tempo total foi reduzido de *2,65s* para *1,15s*, obtendo speedup de *2,31x*, demonstrando que o uso de #raw("MPI_Bsend", lang: "c") desacoplou eficientemente a transmissão das linhas sem bloquear desnecessariamente as tarefas geradoras.
]

= Exercício 2: #text(size: 15pt)[Busca Paralela em Vetores com MPI_Bcast e MPI_Gather]

== Análise do Problema e Estratégia de Paralelização
O objetivo é buscar a primeira ocorrência de um número inteiro (de 0 a 19) em 4 vetores de `100000` elementos ($A$, $B$, $C$ e $D$):
- *Nó 0*: Lê o número especificado pelo usuário e o transmite a todos os 4 nós por meio de #raw("MPI_Bcast", lang: "c"). Ao final, recolhe o vetor de primeiras ocorrências de cada matriz utilizando #raw("MPI_Gather", lang: "c") e imprime os resultados.
- *Todos os Nós (0 a 3)*:
  - Cada nó aloca e inicializa seu respectivo vetor: Nó 0 inicializa $A$, Nó 1 inicializa $B$, Nó 2 inicializa $C$ e Nó 3 inicializa $D$, segundo as expressões do programa sequencial.
  - Executam a busca linear com a função #raw("busca(V, numero)", lang: "c").
  - Submetem o índice retornado (ou `-1` caso não ocorra) ao processo 0 através da chamada coletiva #raw("MPI_Gather", lang: "c").

== Código Desenvolvido (`exercicio2.c`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include <sys/time.h>
#include <mpi.h>
#include "mede_time.h"

#define TAM 100000

static int V[TAM];

int busca(int *X, int numero)
{
    int i = 0, achou = 0, indice;

    while ((achou == 0) && (i < TAM)) {
        if (X[i] == numero) {
            achou = 1;
            indice = i;
        } else {
            i = i + 1;
        }
    }

    if (achou == 0) {
        indice = -1;
    }

    return indice;
}

int main(int argc, char *argv[])
{
    int rank, n_nos, i;
    int numero;
    int indice_local;
    int vet_ocorrencias[4];

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &n_nos);

    if (n_nos != 4) {
        if (rank == 0) {
            fprintf(stderr, "Este programa deve ser executado com exatamente 4 processos.\n");
        }
        MPI_Finalize();
        return 1;
    }

    if (rank == 0) {
        printf("Numero: ");
        fflush(stdout);
        if (scanf("%d", &numero) != 1) {
            numero = 5;
        }
    }

    TIMER_CLEAR;
    TIMER_START;

    MPI_Bcast(&numero, 1, MPI_INT, 0, MPI_COMM_WORLD);

    switch (rank) {
        case 0:
            for (i = 0; i < TAM; i++) V[i] = (i * 2 + 1) % 1000;
            break;
        case 1:
            for (i = 0; i < TAM; i++) V[i] = (i * 3 + 3) % 1000;
            break;
        case 2:
            for (i = 0; i < TAM; i++) V[i] = (i * 5 + 7) % 1000;
            break;
        case 3:
            for (i = 0; i < TAM; i++) V[i] = (i * 4 + 3) % 1000;
            break;
    }

    indice_local = busca(V, numero);

    MPI_Gather(&indice_local, 1, MPI_INT, vet_ocorrencias, 1, MPI_INT, 0, MPI_COMM_WORLD);

    if (rank == 0) {
        char nomes[4] = {'A', 'B', 'C', 'D'};
        for (i = 0; i < 4; i++) {
            if (vet_ocorrencias[i] == -1) {
                printf("MATRIZ %c  não achou\n", nomes[i]);
            } else {
                printf("MATRIZ %c   achou indice=%d\n", nomes[i], vet_ocorrencias[i]);
            }
        }
        TIMER_STOP;
        printf("TEMPO= %f\n", TIMER_ELAPSED);
        fflush(stdout);
    }

    MPI_Finalize();
    return 0;
}
```

== Resultado de Execução
#codly(zebra-fill: none)
#let saida_ex2 = read("saida-ex2.txt")
#raw(saida_ex2, block: true, lang: "saída")

#info(title: [Análise Exercício 2])[
  A combinação das primitivas coletivas #raw("MPI_Bcast", lang: "c") e #raw("MPI_Gather", lang: "c") simplificou a lógica de comunicação eliminando loops de envio manual com tags. O processamento concorrente das 4 matrizes nos nós reduziu o tempo de execução para *~0,00027s*, mantendo a precisão exata dos índices encontrados.
]

= Exercício 3: #text(size: 15pt)[Cálculo de Máximo em Matriz com MPI_Scatter e MPI_Reduce]

== Análise do Problema e Estratégia de Paralelização
O exercício consiste em encontrar o maior elemento da matriz inteira `A[1000][1000]`, inicializada no processo 0 com a relação:
`A[i][j] = i + j`, para `i` e `j` de `0` a `999`.

Como a função $f(i, j) = i + j$ atinge seu valor máximo no ponto extremo $i = 999$ e $j = 999$, o resultado esperado analiticamente é:
$ 999 + 999 = 1998 $

A estratégia paralela utiliza comunicação coletiva em dois estágios:
1. *Distribuição das Linhas (#raw("MPI_Scatter", lang: "c"))*: O processo raiz (#raw("rank == 0", lang: "c")) inicializa a matriz completa $A$ e invoca #raw("MPI_Scatter", lang: "c"), distribuindo blocos contíguos de $K = 1000 / 4 = 250$ linhas para cada um dos 4 processos para a matriz local #raw("local_A", lang: "c").
2. *Cálculo do Máximo Local*: Cada nó percorre suas linhas atribuídas e calcula o maior elemento local (#raw("local_max", lang: "c")).
3. *Redução Global (#raw("MPI_Reduce", lang: "c"))*: Os máximos locais são combinados na raiz utilizando a operação coletiva #raw("MPI_Reduce", lang: "c") com o operador #raw("MPI_MAX", lang: "c"), produzindo diretamente o maior valor global sem necessidade de ordenação ou redução manual.

== Código Desenvolvido (`exercicio3.c`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include <sys/time.h>
#include <mpi.h>
#include "mede_time.h"

#define N 1000
#define NPROCS 4
#define K (N / NPROCS)

static int A[N][N];
static int local_A[K][N];

int main(int argc, char *argv[])
{
    int rank, n_nos;
    int i, j;
    int local_max, global_max;

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &n_nos);

    if (n_nos != NPROCS) {
        if (rank == 0) {
            fprintf(stderr, "Este programa deve ser executado com exatamente %d processos.\n", NPROCS);
        }
        MPI_Finalize();
        return 1;
    }

    if (rank == 0) {
        for (i = 0; i < N; i++) {
            for (j = 0; j < N; j++) {
                A[i][j] = i + j;
            }
        }
    }

    TIMER_CLEAR;
    TIMER_START;

    MPI_Scatter(A, K * N, MPI_INT, local_A, K * N, MPI_INT, 0, MPI_COMM_WORLD);

    local_max = local_A[0][0];
    for (i = 0; i < K; i++) {
        for (j = 0; j < N; j++) {
            if (local_A[i][j] > local_max) {
                local_max = local_A[i][j];
            }
        }
    }

    MPI_Reduce(&local_max, &global_max, 1, MPI_INT, MPI_MAX, 0, MPI_COMM_WORLD);

    if (rank == 0) {
        TIMER_STOP;
        printf("Resultado: %d\n", global_max);
        printf("TEMPO=%f\n", TIMER_ELAPSED);
        fflush(stdout);
    }

    MPI_Finalize();
    return 0;
}
```

== Resultado de Execução
#codly(zebra-fill: none)
#let saida_ex3 = read("saida-ex3.txt")
#raw(saida_ex3, block: true, lang: "saída")

#info(title: [Análise Exercício 3])[
  A execução paralela com 4 processos obteve o resultado #raw("Resultado: 1998", lang: "c"), exatamente como previsto teoricamente. A utilização conjunta de #raw("MPI_Scatter", lang: "c") para particionamento contíguo em blocos de 250 linhas e #raw("MPI_Reduce", lang: "c") com #raw("MPI_MAX", lang: "c") ilustra o padrão idiomático de comunicação coletiva em MPI, combinando divisão de dados uniforme e redução eficiente em tempo logarítmico na árvore de comunicação do MPI.
]

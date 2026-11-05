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
  = Programação com Passagem de Mensagens (MPI): Modelo Master-Slave e Balanceamento Dinâmico\
  #text(size: 13pt)[Aula 8]

  \
]

#show raw.where(block: false, lang: "c"): it => box(
  fill: gray.transparentize(80%),
  inset: 2pt,
  radius: 20%,
  it,
)

= Conceitos Teóricos: Passagem de Mensagens e o Modelo SPMD

A computação em arquiteturas de sistemas distribuídos e agregados de nós (clusters) caracteriza-se pela ausência de memória compartilhada física. Nesses ambientes, a cooperação entre processos concorrentes é estabelecida exclusivamente por meio de passagem de mensagens através de uma rede de interconexão:

- *Modelo SPMD (Single Program, Multiple Data)*: Todas as instâncias do programa executam a mesma imagem de binário executável. A diferenciação do fluxo de execução ocorre em tempo de execução inspecionando o identificador único do processo (#raw("rank", lang: "c")), atribuído pelo comunicador do MPI (#raw("MPI_COMM_WORLD", lang: "c")).
- *Primitivas Ponto a Ponto Bloqueantes*:
  - #raw("MPI_Send(buf, count, dtype, dest, tag, comm)", lang: "c"): Transmite uma mensagem com uma etiqueta específica (#raw("tag", lang: "c")) para o processo de destino especificado. A chamada é bloqueante, retornando apenas após os dados terem sido copiados com segurança para o buffer do sistema ou entregues ao receptor.
  - #raw("MPI_Recv(buf, count, dtype, source, tag, comm, status)", lang: "c"): Bloqueia a execução do processo até que uma mensagem que case com a origem (#raw("source", lang: "c")) e com a etiqueta (#raw("tag", lang: "c")) seja recebida. É possível utilizar comodinguismos como #raw("MPI_ANY_SOURCE", lang: "c") e #raw("MPI_ANY_TAG", lang: "c") para recepcionar mensagens de qualquer remetente em ordem de chegada.
- *Estrutura de Status (#raw("MPI_Status", lang: "c"))*: Ao recepcionar com #raw("MPI_ANY_SOURCE", lang: "c"), os campos #raw("status.MPI_SOURCE", lang: "c") e #raw("status.MPI_TAG", lang: "c") permitem identificar com exatidão qual nó enviou o dado e qual operação foi requisitada.
- *Esquema Mestre-Escravo e Balanceamento Dinâmico de Carga*: Em cargas de trabalho heterogêneas ou imprevisíveis, a divisão estática de iterações degrada o desempenho devido a tempos desiguais de finalização. No padrão mestre-escravo com self-scheduling (granularidade de chunk = 1), o processo coordenador (#raw("rank == 0", lang: "c")) despacha uma carga inicial a cada escravo (#raw("rank > 0", lang: "c")) e, sob demanda, entrega a próxima iteração tão logo o escravo retorne seu resultado prévio, finalizando o pool ao enviar uma mensagem com tag especial (#raw("FIM_TAG", lang: "c")).

= Exercício 1: #text(size: 15pt)[Busca Paralela de Ocorrências em Vetor com MPI]

== Análise do Problema e Estratégia de Paralelização
O objetivo consiste em determinar o número de ocorrências de um valor inteiro escolhido pelo usuário em um vetor de `100000` elementos. O processo #raw("rank = 0", lang: "c") inicializa os dados segundo a expressão:
`vetor[i] = (i * 3) % 100 + i % 150` para `i` de 0 a `99999`.

Para paralelizar a busca utilizando comunicação ponto a ponto:
1. *Distribuição de Dados*: O processo com #raw("rank == 0", lang: "c") obtém o valor do elemento buscado (#raw("elemento", lang: "c")) e inicializa o vetor global. Em seguida, particiona o vetor em blocos contíguos de tamanho `k = n / n_nos` (tratando eventuais restos no processo 0) e transmite o elemento buscado e a fatia do vetor para cada escravo via #raw("MPI_Send", lang: "c").
2. *Processamento Local*: Cada processo (inclusive o processo 0 em sua fatia local) varre seu segmento do vetor e contabiliza as ocorrências locais (#raw("ocorrencias_parcial", lang: "c")).
3. *Coleta e Redução dos Resultados*: Os processos escravos enviam sua contagem parcial para o processo mestre via #raw("MPI_Send", lang: "c"). O processo mestre recebe as contagens parciais utilizando #raw("MPI_Recv", lang: "c") com curinga #raw("MPI_ANY_SOURCE", lang: "c"), acumula no total geral (#raw("ocorrencias_total", lang: "c")) e imprime o resultado na saída padrão.

== Código Desenvolvido (`exercicio1.c`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include <mpi.h>

int main(int argc, char *argv[])
{
    int n, n_nos, rank;
    MPI_Status status;
    int vetor[100000];
    int i, k, resto;
    int ocorrencias_parcial, ocorrencias_total, ocorrencias;
    int elemento = 0;

    MPI_Init(&argc, &argv);
    MPI_Comm_size(MPI_COMM_WORLD, &n_nos);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);

    n = 100000;
    k = n / n_nos;
    resto = n % n_nos;

    if (rank == 0) {
        if (argc > 1) {
            elemento = atoi(argv[1]);
        } else {
            printf("Digite o elemento a ser buscado: ");
            fflush(stdout);
            if (scanf("%d", &elemento) != 1) {
                MPI_Abort(MPI_COMM_WORLD, 1);
            }
        }

        for (i = 0; i < n; i++) {
            vetor[i] = (i * 3) % 100 + i % 150;
        }

        for (i = 1; i < n_nos; i++) {
            MPI_Send(&elemento, 1, MPI_INT, i, 9, MPI_COMM_WORLD);
            MPI_Send(&vetor[resto + k * i], k, MPI_INT, i, 10, MPI_COMM_WORLD);
        }
    } else {
        MPI_Recv(&elemento, 1, MPI_INT, 0, 9, MPI_COMM_WORLD, &status);
        MPI_Recv(vetor, k, MPI_INT, 0, 10, MPI_COMM_WORLD, &status);
    }

    ocorrencias_parcial = 0;
    int limite = (rank == 0) ? (k + resto) : k;
    for (i = 0; i < limite; i++) {
        if (vetor[i] == elemento) {
            ocorrencias_parcial++;
        }
    }

    if (rank == 0) {
        ocorrencias_total = ocorrencias_parcial;
        for (i = 1; i < n_nos; i++) {
            MPI_Recv(&ocorrencias, 1, MPI_INT, MPI_ANY_SOURCE, 11, MPI_COMM_WORLD, &status);
            ocorrencias_total += ocorrencias;
        }
        printf("Elemento buscado: %d\n", elemento);
        printf("Ocorrencias = %d\n", ocorrencias_total);
        fflush(stdout);
    } else {
        MPI_Send(&ocorrencias_parcial, 1, MPI_INT, 0, 11, MPI_COMM_WORLD);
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
  A contagem paralela com 4 processos reproduz com exatidão os resultados esperados:
  - Elemento `20`: *334* ocorrências.
  - Elemento `120`: *1335* ocorrências.
  - Elemento `250`: *0* ocorrências (uma vez que o valor máximo gerado pela soma dos módulos é $(100 - 1) + (150 - 1) = 248$).
  A partição uniforme de dados e a redução via passagem de mensagens ponto a ponto garantem corretude sem nenhuma contenção de dados.
]

= Exercício 2: #text(size: 15pt)[Balanceamento de Carga Dinâmico Mestre-Escravo em MPI]

== Análise do Problema e Estratégia de Paralelização
O programa sequencial original (`aula8-ex2-seq.c`) realiza 50 iterações em que, a cada passo, matrizes $A$, $B$ e $C$ são alocadas com dimensões heterogêneas `tam[iter]` lidas do arquivo `tamanho`. O produto de matrizes $C = A times B$ e o cálculo do valor máximo da matriz $C$ possuem complexidade $O(N^3)$, gerando tempos de computação altamente assimétricos entre diferentes iterações.

Uma divisão estática das 50 iterações entre os processos provocaria grande ociosidade (idle time), pois processos atribuídos a matrizes menores terminariam muito antes daqueles com matrizes de dimensões próximas a `1200 x 1200`.

Para prover balanceamento de carga dinâmico, foi adotado o algoritmo mestre-escravo com self-scheduling de tamanho de bloco 1 (chunk = 1), executado com 5 processos MPI:

- *Processo Mestre (#raw("rank == 0", lang: "c"))*:
  1. Mantém o ponteiro da próxima iteração (#raw("iter_corrente = 0", lang: "c")) e a variável agregadora global #raw("max_final = 0", lang: "c").
  2. Inicialmente, despacha uma iteração para cada processo escravo (#raw("i = 1", lang: "c") até #raw("nprocs - 1", lang: "c")) com a etiqueta #raw("WORK_TAG", lang: "c").
  3. No laço principal (#raw("while (iter_corrente < 50)", lang: "c")), aguarda o término de qualquer processo escravo via #raw("MPI_Recv", lang: "c") com #raw("MPI_ANY_SOURCE", lang: "c"), atualiza #raw("max_final", lang: "c") com o valor máximo retornado e envia imediatamente a próxima iteração (#raw("iter_corrente++", lang: "c")) para o escravo recém-liberado (#raw("status.MPI_SOURCE", lang: "c")).
  4. Quando todas as iterações tiverem sido despachadas, recebe os últimos resultados das tarefas que ainda estavam sendo processadas por cada um dos #raw("nprocs - 1", lang: "c") escravos.
  5. Envia uma mensagem com etiqueta de finalização (#raw("FIM_TAG", lang: "c")) para todos os escravos e para a medição do cronômetro.
- *Processos Escravos (#raw("rank != 0", lang: "c"))*:
  1. Carregam o vetor de dimensões a partir do arquivo binário `tamanho`.
  2. Em um laço contínuo, recebem a mensagem do processo 0. Se a etiqueta for #raw("FIM_TAG", lang: "c"), encerram o laço e chamam #raw("MPI_Finalize()", lang: "c").
  3. Caso recebam uma iteração válida com #raw("WORK_TAG", lang: "c"), inicializam as matrizes para a dimensão correspondente `tam[iter]`, calculam $C = A times B$, obtêm o máximo de $C$ e enviam o valor encontrado de volta ao processo mestre.

== Código Desenvolvido (`exercicio2.c`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include <sys/time.h>
#include <mpi.h>
#include "mede_time.h"

#define WORK_TAG 1
#define FIM_TAG 2
#define NUM_ITERACOES 50

static int tam[NUM_ITERACOES];
static int A[1200][1200], B[1200][1200], C[1200][1200];

int main(int argc, char *argv[])
{
    int rank, nprocs;
    MPI_Status status;

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &nprocs);

    if (rank == 0) {
        int iter_corrente = 0;
        int max_final = 0;
        int max_val;
        int i;

        TIMER_CLEAR;
        TIMER_START;

        for (i = 1; i < nprocs && iter_corrente < NUM_ITERACOES; i++) {
            MPI_Send(&iter_corrente, 1, MPI_INT, i, WORK_TAG, MPI_COMM_WORLD);
            iter_corrente++;
        }

        while (iter_corrente < NUM_ITERACOES) {
            MPI_Recv(&max_val, 1, MPI_INT, MPI_ANY_SOURCE, WORK_TAG, MPI_COMM_WORLD, &status);
            if (max_final < max_val) {
                max_final = max_val;
            }
            MPI_Send(&iter_corrente, 1, MPI_INT, status.MPI_SOURCE, WORK_TAG, MPI_COMM_WORLD);
            iter_corrente++;
        }

        for (i = 1; i < nprocs; i++) {
            MPI_Recv(&max_val, 1, MPI_INT, MPI_ANY_SOURCE, WORK_TAG, MPI_COMM_WORLD, &status);
            if (max_final < max_val) {
                max_final = max_val;
            }
        }

        for (i = 1; i < nprocs; i++) {
            MPI_Send(0, 0, MPI_INT, i, FIM_TAG, MPI_COMM_WORLD);
        }

        TIMER_STOP;
        printf("TEMPO : %12.7f\n", TIMER_ELAPSED);
        printf("MAXIMO FINAL=%d\n", max_final);
        fflush(stdout);
    } else {
        FILE *f = fopen("tamanho", "r");
        if (!f) {
            f = fopen("respostas/tamanho", "r");
        }
        if (!f) {
            f = fopen("../Códigos Aula 08/tamanho", "r");
        }
        if (!f) {
            fprintf(stderr, "Erro ao abrir arquivo tamanho no rank %d\n", rank);
            MPI_Abort(MPI_COMM_WORLD, 1);
        }
        if (fread(tam, sizeof(int), NUM_ITERACOES, f) != NUM_ITERACOES) {
            fprintf(stderr, "Erro ao ler dados do arquivo tamanho no rank %d\n", rank);
            fclose(f);
            MPI_Abort(MPI_COMM_WORLD, 1);
        }
        fclose(f);

        int iter;
        while (1) {
            MPI_Recv(&iter, 1, MPI_INT, 0, MPI_ANY_TAG, MPI_COMM_WORLD, &status);
            if (status.MPI_TAG == FIM_TAG) {
                break;
            }

            int tamanho_matriz = tam[iter];
            int i, j, k;

            for (i = 0; i < tamanho_matriz; i++) {
                for (j = 0; j < tamanho_matriz; j++) {
                    A[i][j] = 1;
                    B[i][j] = 1;
                    C[i][j] = 0;
                }
            }

            for (i = 0; i < tamanho_matriz; i++) {
                for (k = 0; k < tamanho_matriz; k++) {
                    for (j = 0; j < tamanho_matriz; j++) {
                        C[i][j] += A[i][k] * B[k][j];
                    }
                }
            }

            int max_local = 0;
            for (i = 0; i < tamanho_matriz; i++) {
                for (j = 0; j < tamanho_matriz; j++) {
                    if (max_local < C[i][j]) {
                        max_local = C[i][j];
                    }
                }
            }

            MPI_Send(&max_local, 1, MPI_INT, 0, WORK_TAG, MPI_COMM_WORLD);
        }
    }

    MPI_Finalize();
    return 0;
}
```

== Resultado de Execução
#codly(zebra-fill: none)
#let saida_ex2 = read("saida-ex2.txt")
#raw(saida_ex2, block: true, lang: "saída")

#info(title: [Análise de Desempenho e Balanceamento de Carga])[
  #table(
    columns: (1fr, 1fr, 1fr),
    align: center,
    [*Versão*], [*Tempo de Execução*], [*Speedup*],
    [Sequencial (`aula8-ex2-seq.c`)], [2,7618 s], [1,00x],
    [Paralelo MPI (5 processos / 4 escravos)], [0,8660 s], [*3,19x*],
  )

  O resultado final obtido foi #raw("MAXIMO FINAL = 1129", lang: "c"), idêntico ao da versão sequencial. Com 4 processos trabalhadores dedicados à computação e 1 processo mestre gerenciando a fila de tarefas, o tempo caiu de *2,76s* para *0,86s*, resultando em um speedup de *3,19x* (eficiência de aproximadamente *80%*).

  Essa expressiva eficiência em uma carga de processamento comprovadamente heterogênea evidencia a eficácia do autoagendamento dinâmico (self-scheduling): escravos que recebem multiplicações menores rapidamente retornam seus resultados e recebem novos trabalhos, eliminando a ociosidade que ocorreria em uma distribuição estática em blocos.
]

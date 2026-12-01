#import "@preview/codly:1.3.0": *
#import "@preview/codly-languages:0.1.1": *
#import "@preview/gentle-clues:1.2.0": *
#import "@preview/lilaq:0.5.0" as lq
#show: codly-init.with()

#set page(margin: 1.5cm)
#set text(font: "Barlow", size: 10.5pt, lang: "pt")

#show heading.where(level: 1): set text(size: 17pt)
#show heading.where(level: 2): set text(size: 13pt)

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
  = Projeto Final: Otimização e Paralelização de Busca de Cadeias Genômicas\
  #text(size: 12pt)[Relatório Técnico de Engenharia e Avaliação de Desempenho]

  \
]

#show raw.where(block: false): it => box(
  fill: gray.transparentize(80%),
  inset: 2pt,
  radius: 20%,
  it,
)

= Introdução e Descrição do Problema

O problema proposto consiste em localizar e contabilizar o número exato de ocorrências de uma sequência de cadeias genômicas multilinha (`arquivo1`) dentro de uma base de sequências de grande porte (`arquivo2`).

Cada sequência genômica é uma cadeia de caracteres delimitada por quebra de linha (`\n`), exceto possivelmente a última linha do arquivo. Uma ocorrência válida ocorre quando $M$ linhas consecutivas em `arquivo2` coincidem integralmente com as $M$ linhas descritas em `arquivo1`.

De acordo com a especificação do projeto, ocorrências sobrepostas são estritamente proibidas. Quando uma correspondência completa é identificada a partir de uma linha $L$, a busca subsequente deve recomeçar *imediatamente na linha seguinte ao término da ocorrência encontrada* ($L + M$), sem permitir que sufixos da ocorrência anterior façam parte de novas correspondências.

== Resumo das Implementações
A seguir está um resumo das implementações desenvolvidas:
1. *Versão Base Sequencial (`busca-cadeia.c`):* Implementação fornecida utilizando a biblioteca `stdio`, com leitura linha a linha via #raw("fgets", lang: "c") e _seeking_ usando #raw("fseek", lang: "c").
2. *Versão 1 - Base Paralela (`busca-cadeia-omp.c`):* Paralelização com OpenMP da solução fornecida, particionando o arquivo com descritores independentes e alinhamento de bordas.
3. *Versão 2 - Nova Sequencial Otimizada (`busca-cadeia-novo.c`):* Substituição das funções da biblioteca `stdio` pelo uso de memória virtual mapeada (#raw("mmap", lang: "c")) e regras para descarte rápido de linhas.
4. *Versão 3 - Nova Paralela Otimizada (`busca-cadeia-novo-omp.c`):* Paralelização com OpenMP da nova solução em memória mapeada compartilhada.

= Versão 1: #text(size: 14pt)[Paralelização da Solução Base (OpenMP)]

== Análise de Gargalos e Desafios de Paralelização
A versão sequencial original apresentava três pontos de contenção crítica para a paralelização direta:
- *Descritor Global #raw("FILE *f2", lang: "c"):* O ponteiro de arquivo mantinha estado interno compartilhado. Para evitar corrupção de memória e disputa por travas da `glibc`, cada thread OpenMP deve instanciar seu próprio descritor independente via #raw("fopen(arq2, \"r\")", lang: "c").
- *Quebra de Linhas no Corte de Blocos:* Ao particionar `arquivo2` uniformemente por bytes (`t * (arq2_size / P)`), o corte frequentemente cai no meio de uma linha. No caso do `arquivo2-t1`, a divisão atinge a linha 96 exatamente antes da sequência `AACCC\n`. Caso a thread seguinte iniciasse naquele ponto sem consumir o restante da linha, detectaria uma ocorrência falsa (16 em vez de 15).
- *Casamento Cruzando Fronteiras entre Threads:* No `arquivo2-t2`, o padrão possui 4 linhas. Uma ocorrência válida possui suas duas primeiras linhas no bloco da Thread 0 e as duas últimas no bloco da Thread 1. Confinar cada thread ao seu intervalo causaria a perda de 3 ocorrências no arquivo (20 em vez de 23).

== Solução Implementada
Para solucionar ambos os desafios:
1. *Alinhamento de Linhas:* Para toda thread $t > 0$, verifica-se o caractere anterior ao corte. Se for diferente de `\n`, consomem-se os caracteres restantes até encontrar o próximo `\n`, definindo o início real `start_pos[t]`.
2. *Continuidade na Borda:* Cada thread $t$ só é autorizada a *iniciar* correspondências dentro do intervalo `[start_pos[t], start_pos[t+1])`. Porém, caso inicie um casamento que se estenda além de `start_pos[t+1]`, a thread tem permissão para continuar a leitura e validar o padrão completo.
3. *Redução Segura:* As contagens parciais são acumuladas com a cláusula #raw("reduction(+:ocorrencias)", lang: "c").

== Código-Fonte: `busca-cadeia-omp.c`
#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <omp.h>
#include "mede_time.h"

#define SIZE 100
#define MAX_LINHAS_arquivo1 1000
#define NOME_ARQ_SIZE 50
#define TRUE 1
#define FALSE 0

char sequencia_busca[MAX_LINHAS_arquivo1][SIZE];
int size_sequencia_busca;

int busca_linha(FILE *f, long *i_seq, long i_linha_seq_busca) {
  char buff[SIZE];
  int achou_linha, i, size_seq, size_sequencia_busca;
  size_sequencia_busca = strlen(sequencia_busca[i_linha_seq_busca]);
  if (fgets(buff, SIZE, f) == NULL) return FALSE;
  size_seq = strlen(buff);
  *i_seq = *i_seq + size_seq;
  achou_linha = FALSE;
  if (size_sequencia_busca == size_seq) {
    achou_linha = TRUE;
    for (i = 0; i < (size_sequencia_busca - 1); i++) {
      if (sequencia_busca[i_linha_seq_busca][i] != buff[i]) {
        achou_linha = FALSE; break;
      }
    }
  }
  return achou_linha;
}

int main(int argc, char *argv[]) {
  char arq1[NOME_ARQ_SIZE], arq2[NOME_ARQ_SIZE];
  long ocorrencias = 0, arq1_size, arq2_size, linha;
  int num_threads = (argc >= 4) ? atoi(argv[3]) : 4;
  FILE *f1, *f2;

  TIMER_CLEAR;
  if (argc >= 3) {
    strncpy(arq1, argv[1], NOME_ARQ_SIZE - 1);
    strncpy(arq2, argv[2], NOME_ARQ_SIZE - 1);
  }
  f1 = fopen(arq1, "r"); f2 = fopen(arq2, "r");
  if (!f1 || !f2) exit(1);

  TIMER_START;
  fseek(f2, 0L, SEEK_END); arq2_size = ftell(f2); fseek(f2, 0L, SEEK_SET);
  linha = 0;
  while (!feof(f1)) {
    if (fgets(sequencia_busca[linha], SIZE, f1) != NULL) linha++;
  }
  fclose(f1);

  long *start_pos = (long *)malloc((num_threads + 1) * sizeof(long));
  start_pos[0] = 0;
  for (int t = 1; t < num_threads; t++) {
    long target = t * (arq2_size / num_threads);
    fseek(f2, target - 1, SEEK_SET);
    if (fgetc(f2) == '\n') start_pos[t] = target;
    else {
      int c;
      while ((c = fgetc(f2)) != EOF && c != '\n');
      start_pos[t] = ftell(f2);
    }
  }
  start_pos[num_threads] = arq2_size;
  fclose(f2);

  #pragma omp parallel num_threads(num_threads) reduction(+:ocorrencias)
  {
    int tid = omp_get_thread_num();
    FILE *my_f2 = fopen(arq2, "r");
    long i_seq = start_pos[tid], end_pos = start_pos[tid + 1];
    fseek(my_f2, i_seq, SEEK_SET);

    while (i_seq < end_pos) {
      int achou = TRUE, primeira_seq = FALSE;
      long linha_seq_busca = 0, i_seq_segunda = 0;
      while ((linha_seq_busca < linha) && (i_seq < arq2_size)) {
        if ((achou = busca_linha(my_f2, &i_seq, linha_seq_busca)) == FALSE) break;
        else if (primeira_seq == FALSE) { primeira_seq = TRUE; i_seq_segunda = i_seq; }
        linha_seq_busca++;
      }
      if ((achou == TRUE) && (linha_seq_busca > linha - 1)) ocorrencias++;
      else if (primeira_seq == TRUE) { i_seq = i_seq_segunda; fseek(my_f2, i_seq, SEEK_SET); }
    }
    fclose(my_f2);
  }
  free(start_pos);
  TIMER_STOP;
  printf("Tempo: %f \n", TIMER_ELAPSED);
  printf("Total de ocorrencias = %ld\n", ocorrencias);
  return 0;
}
```

== Resultado de Execução (`arquivo2-0x200000` com 4 threads)
#let saida_v1 = read("saida-v1.txt")
#raw(saida_v1, block: true, lang: "saída")

= Versão 2: #text(size: 14pt)[Nova Solução Sequencial Otimizada]

== Justificativa das Estratégias de Engenharia
Embora a Versão 1 ofereça aceleração através de múltiplas threads, ela continua refém da sobrecarga intrínseca da biblioteca `stdio`:
1. *Eliminação da Cópia Dupla de Memória via #raw("mmap", lang: "c"):* O código original realiza cópias repetidas de dados entre espaço de kernel, buffers internos do `stdio` e strings locais (#raw("char buff[100]", lang: "c")). Na Versão 2, o arquivo é mapeado diretamente no espaço de memória virtual do processo através de #raw("mmap(NULL, arq2_size, PROT_READ, MAP_SHARED | MAP_POPULATE, fd, 0)", lang: "c"). Não há alocação de buffers intermediários nem cópias em espaço de usuário.
2. *Readahead com #raw("madvise", lang: "c"):* A chamada #raw("madvise(text, arq2_size, MADV_SEQUENTIAL | MADV_WILLNEED)", lang: "c") instrui o subsistema de memória do kernel a pré-carregar páginas contíguas em segundo plano via DMA, aproveitando melhor a largura de banda de leitura.
3. *Seeking em Registrador:* No código base, quando a verificação falhava após a primeira linha casada, um #raw("fseek", lang: "c") para trás descartava buffers e acionava chamadas de sistema. Na nova versão, o _seeking_ é uma simples atribuição de ponteiro na memória (#raw("p = nl + 1;", lang: "c")).
4. *Descarte Rápido de Linhas com #raw("memchr", lang: "c"):* O genoma é composto essencialmente por 4 bases (A, C, G, T). Ao testar se #raw("*p != pat_first[0]", lang: "c"), descartamos cerca de 75% das linhas de imediato. Para saltar até o final da linha descartada, utilizamos #raw("memchr(p, '\\n', ...)", lang: "c"), cuja implementação na `glibc` é significativamente mais rápida do que implementar a busca manualmente caractere a caractere.

== Código-Fonte: `busca-cadeia-novo.c`
#codly(zebra-fill: luma(245))
```c
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include "mede_time.h"

#define SIZE 100
#define MAX_LINHAS 1000
#define NOME_ARQ_SIZE 50

char sequencia_busca[MAX_LINHAS][SIZE];
size_t pat_len[MAX_LINHAS];
char pat_first[MAX_LINHAS];
long n_linhas = 0;

int main(int argc, char *argv[]) {
  char arq1[NOME_ARQ_SIZE], arq2[NOME_ARQ_SIZE];
  long ocorrencias = 0;
  FILE *f1;
  int fd2;
  struct stat st;
  size_t arq2_size;
  const char *text, *p, *end;

  TIMER_CLEAR;
  if (argc >= 3) {
    strncpy(arq1, argv[1], NOME_ARQ_SIZE - 1);
    strncpy(arq2, argv[2], NOME_ARQ_SIZE - 1);
  }
  f1 = fopen(arq1, "r"); fd2 = open(arq2, O_RDONLY);
  fstat(fd2, &st); arq2_size = (size_t)st.st_size;

  TIMER_START;
  n_linhas = 0;
  while (!feof(f1)) {
    if (fgets(sequencia_busca[n_linhas], SIZE, f1) != NULL) {
      pat_len[n_linhas] = strlen(sequencia_busca[n_linhas]);
      pat_first[n_linhas] = sequencia_busca[n_linhas][0];
      n_linhas++;
    }
  }
  fclose(f1);

  text = (const char *)mmap(NULL, arq2_size, PROT_READ, MAP_SHARED | MAP_POPULATE, fd2, 0);
  close(fd2);
  madvise((void *)text, arq2_size, MADV_SEQUENTIAL | MADV_WILLNEED);

  p = text; end = text + arq2_size;
  while (p < end) {
    if (*p != pat_first[0]) {
      const char *nl = (const char *)memchr(p, '\n', end - p);
      if (!nl) break;
      p = nl + 1;
      continue;
    }
    const char *cand_start = p, *cur = p;
    int match = 1;
    for (int l = 0; l < n_linhas; l++) {
      const char *nl = (const char *)memchr(cur, '\n', end - cur);
      size_t cur_len = nl ? (size_t)(nl - cur + 1) : (size_t)(end - cur);
      if (cur_len != pat_len[l] || (pat_len[l] > 1 && memcmp(cur, sequencia_busca[l], pat_len[l] - 1) != 0)) {
        match = 0; break;
      }
      cur = nl ? nl + 1 : end;
    }
    if (match) { ocorrencias++; p = cur; }
    else {
      const char *nl = (const char *)memchr(cand_start, '\n', end - cand_start);
      if (!nl) break;
      p = nl + 1;
    }
  }
  munmap((void *)text, arq2_size);
  TIMER_STOP;
  printf("Tempo: %f \n", TIMER_ELAPSED);
  printf("Total de ocorrencias = %ld\n", ocorrencias);
  return 0;
}
```

== Resultado de Execução (`arquivo2-0x200000` em 1 thread)
#let saida_v2 = read("saida-v2.txt")
#raw(saida_v2, block: true, lang: "saída")

= Versão 3: #text(size: 14pt)[Paralelização da Nova Solução (OpenMP)]

== Arquitetura com Memória Mapeada Compartilhada
Na Versão 3, combinamos o mapeamento em memória virtual via #raw("mmap", lang: "c") com o paralelismo de dados do OpenMP:
- *Compartilhamento Direto de Memória:* Como a memória mapeada é estritamente de leitura (#raw("PROT_READ", lang: "c")), todas as threads OpenMP leem concorrentemente a partir do mesmo ponteiro base (#raw("const char *text", lang: "c")). Não há necessidade de instanciar descritores de arquivo, eliminando qualquer contenção de chamadas de sistema no sistema operacional.
- *Particionamento Balanceado em Memória:* As fronteiras de blocos são calculadas diretamente em tempo de execução via deslocamentos em memória e alinhadas ao próximo caractere `\n` via #raw("memchr", lang: "c").

== Código-Fonte: `busca-cadeia-novo-omp.c`
#codly(zebra-fill: luma(245))
```c
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <omp.h>
#include "mede_time.h"

#define SIZE 100
#define MAX_LINHAS 1000
#define NOME_ARQ_SIZE 50

char sequencia_busca[MAX_LINHAS][SIZE];
size_t pat_len[MAX_LINHAS];
char pat_first[MAX_LINHAS];
long n_linhas = 0;

int main(int argc, char *argv[]) {
  char arq1[NOME_ARQ_SIZE], arq2[NOME_ARQ_SIZE];
  long ocorrencias = 0;
  FILE *f1;
  int fd2, num_threads = (argc >= 4) ? atoi(argv[3]) : 4;
  struct stat st;
  size_t arq2_size;
  const char *text;

  TIMER_CLEAR;
  if (argc >= 3) {
    strncpy(arq1, argv[1], NOME_ARQ_SIZE - 1);
    strncpy(arq2, argv[2], NOME_ARQ_SIZE - 1);
  }
  f1 = fopen(arq1, "r"); fd2 = open(arq2, O_RDONLY);
  fstat(fd2, &st); arq2_size = (size_t)st.st_size;

  TIMER_START;
  n_linhas = 0;
  while (!feof(f1)) {
    if (fgets(sequencia_busca[n_linhas], SIZE, f1) != NULL) {
      pat_len[n_linhas] = strlen(sequencia_busca[n_linhas]);
      pat_first[n_linhas] = sequencia_busca[n_linhas][0];
      n_linhas++;
    }
  }
  fclose(f1);

  text = (const char *)mmap(NULL, arq2_size, PROT_READ, MAP_SHARED | MAP_POPULATE, fd2, 0);
  close(fd2);
  madvise((void *)text, arq2_size, MADV_SEQUENTIAL | MADV_WILLNEED);

  const char **start_ptr = (const char **)malloc((num_threads + 1) * sizeof(const char *));
  start_ptr[0] = text;
  for (int t = 1; t < num_threads; t++) {
    size_t target_offset = t * (arq2_size / num_threads);
    if (text[target_offset - 1] == '\n') start_ptr[t] = text + target_offset;
    else {
      const char *nl = (const char *)memchr(text + target_offset, '\n', text + arq2_size - (text + target_offset));
      start_ptr[t] = nl ? nl + 1 : text + arq2_size;
    }
  }
  start_ptr[num_threads] = text + arq2_size;
  const char *end_text = text + arq2_size;

  #pragma omp parallel num_threads(num_threads) reduction(+:ocorrencias)
  {
    int tid = omp_get_thread_num();
    const char *p = start_ptr[tid], *limit = start_ptr[tid + 1];
    while (p < limit) {
      if (*p != pat_first[0]) {
        const char *nl = (const char *)memchr(p, '\n', limit - p);
        if (!nl) {
          nl = (const char *)memchr(p, '\n', end_text - p);
          if (!nl) break;
          p = nl + 1; break;
        }
        p = nl + 1; continue;
      }
      const char *cand_start = p, *cur = p;
      int match = 1;
      for (int l = 0; l < n_linhas; l++) {
        const char *nl = (const char *)memchr(cur, '\n', end_text - cur);
        size_t cur_len = nl ? (size_t)(nl - cur + 1) : (size_t)(end_text - cur);
        if (cur_len != pat_len[l] || (pat_len[l] > 1 && memcmp(cur, sequencia_busca[l], pat_len[l] - 1) != 0)) {
          match = 0; break;
        }
        cur = nl ? nl + 1 : end_text;
      }
      if (match) { ocorrencias++; p = cur; }
      else {
        const char *nl = (const char *)memchr(cand_start, '\n', end_text - cand_start);
        if (!nl) break;
        p = nl + 1;
      }
    }
  }
  free(start_ptr);
  munmap((void *)text, arq2_size);
  TIMER_STOP;
  printf("Tempo: %f \n", TIMER_ELAPSED);
  printf("Total de ocorrencias = %ld\n", ocorrencias);
  return 0;
}
```

== Resultado de Execução (`arquivo2-0x200000` com 4 threads)
#let saida_v3 = read("saida-v3.txt")
#raw(saida_v3, block: true, lang: "saída")

= Validação de Corretude e Testes Adicionais

Para garantir a estrita conformidade com as regras de contagem e ausência de sobreposição, todas as versões foram submetidas ao conjunto integral de testes de referência e testes adicionais de borda com 4 threads:

#figure(
  table(
    columns: (1.5fr, 1.8fr, 0.8fr, 1.2fr, 1.2fr),
    [*Arquivo 1*], [*Arquivo 2*], [*Threads*], [*Esperado*], [*Obtido*],
    [`arquivo1-t1`], [`arquivo2-t1`], [4], [15], [15],
    [`arquivo1-t2`], [`arquivo2-t2`], [4], [23], [23],
    [`arquivo1`], [`arquivo2-0`], [4], [7], [7],
    [`arquivo1b`], [`arquivo2b`], [4], [3], [3],
    [`arquivo1`], [`arquivo2-0x1000`], [4], [7.000], [7.000],
    [`arquivo1`], [`arquivo2-0x100000`], [4], [700.000], [700.000],
    [`arquivo1`], [`arquivo2-0x200000`], [4], [1.400.000], [1.400.000],
  ),
  caption: [Validação da contagem de ocorrências em todos os conjuntos de teste.],
)

== Saída dos Testes Adicionais de Borda (Casos Críticos de Quebra de Bloco)
#let saida_ta = read("saida-testes-adicionais.txt")
#raw(saida_ta, block: true, lang: "saída")

= Avaliação Experimental e Análise de Desempenho

Todas as medições apresentadas a seguir foram obtidas a partir da média aritmética de *10 execuções independentes*, acompanhadas do respectivo desvio padrão amostral, executadas em ambiente dedicado.

== 1. Variação do Tamanho do Arquivo (4 Threads nas Versões Paralelas)

Os gráficos abaixo ilustram o comportamento das quatro implementações frente ao crescimento do arquivo `arquivo2` (`4,5 KB`, `4,4 MB`, `440 MB` e `880 MB`), com uso de 4 threads nas versões paralelas.

#let c_base = rgb("#5C85D6")
#let c_v1 = rgb("#E07A5F")
#let c_v2 = rgb("#3D9970")
#let c_v3 = rgb("#8E44AD")

#let xs_size = (0, 1, 2, 3)
#let t_base = (0.0000304, 0.0065635, 0.6436939, 1.2898121)
#let e_base = (0.0000016, 0.0001217, 0.0049277, 0.0074698)
#let t_v1 = (0.0001419, 0.0019580, 0.1800327, 0.3593348)
#let e_v1 = (0.0000064, 0.0000935, 0.0042056, 0.0053192)
#let t_v2 = (0.0000316, 0.0009781, 0.0755250, 0.1488666)
#let e_v2 = (0.0000022, 0.0000035, 0.0006982, 0.0016775)
#let t_v3 = (0.0000909, 0.0006609, 0.0345673, 0.0662527)
#let e_v3 = (0.0000056, 0.0000571, 0.0003967, 0.0005167)

#figure(
  lq.diagram(
    width: 14.5cm,
    height: 6.5cm,
    yscale: "log",
    ylim: (1e-5, 3),
    ylabel: [Tempo Médio de Execução (s)],
    xlabel: [Tamanho do `arquivo2`],
    legend: (position: top + left),
    xaxis: (
      ticks: (
        "Base 1x\n(4,5 KB)",
        "1.000x\n(4,4 MB)",
        "100.000x\n(440 MB)",
        "200.000x\n(880 MB)",
      ).enumerate(),
      subticks: none,
    ),
    lq.bar(
      xs_size,
      t_base,
      width: 0.18,
      offset: -0.27,
      base: 1e-5,
      fill: c_base,
      label: [Base Sequencial],
    ),
    lq.bar(
      xs_size,
      t_v1,
      width: 0.18,
      offset: -0.09,
      base: 1e-5,
      fill: c_v1,
      label: [V1 (Base OMP 4t)],
    ),
    lq.bar(
      xs_size,
      t_v2,
      width: 0.18,
      offset: 0.09,
      base: 1e-5,
      fill: c_v2,
      label: [V2 (Novo Seq)],
    ),
    lq.bar(
      xs_size,
      t_v3,
      width: 0.18,
      offset: 0.27,
      base: 1e-5,
      fill: c_v3,
      label: [V3 (Novo OMP 4t)],
    ),
    lq.plot(
      xs_size.map(x => x - 0.27),
      t_base,
      yerr: e_base,
      stroke: none,
      mark: none,
      color: black,
    ),
    lq.plot(
      xs_size.map(x => x - 0.09),
      t_v1,
      yerr: e_v1,
      stroke: none,
      mark: none,
      color: black,
    ),
    lq.plot(
      xs_size.map(x => x + 0.09),
      t_v2,
      yerr: e_v2,
      stroke: none,
      mark: none,
      color: black,
    ),
    lq.plot(
      xs_size.map(x => x + 0.27),
      t_v3,
      yerr: e_v3,
      stroke: none,
      mark: none,
      color: black,
    ),
  ),
  caption: [Tempo médio de execução (escala logarítmica) e desvio padrão para os quatro tamanhos de arquivo.],
)

#let xs_sp = (0, 1, 2)
#let sp_v1 = (3.35, 3.58, 3.59)
#let sp_v2 = (6.71, 8.52, 8.66)
#let sp_v3 = (9.93, 18.62, 19.47)

#figure(
  lq.diagram(
    width: 13.5cm,
    height: 5.5cm,
    ylim: (0, 22),
    ylabel: [Speedup],
    xlabel: [Tamanho do `arquivo2`],
    legend: (position: top + left),
    xaxis: (
      ticks: (
        "1.000x (4,4 MB)",
        "100.000x (440 MB)",
        "200.000x (880 MB)",
      ).enumerate(),
      subticks: none,
    ),
    lq.bar(
      xs_sp,
      sp_v1,
      width: 0.22,
      offset: -0.24,
      fill: c_v1,
      label: [V1 (Base OMP 4t)],
    ),
    lq.bar(
      xs_sp,
      sp_v2,
      width: 0.22,
      offset: 0.0,
      fill: c_v2,
      label: [V2 (Novo Seq)],
    ),
    lq.bar(
      xs_sp,
      sp_v3,
      width: 0.22,
      offset: 0.24,
      fill: c_v3,
      label: [V3 (Novo OMP 4t)],
    ),
  ),
  caption: [Speedup obtido pelas versões otimizadas e paralelas em relação à versão Base Sequencial.],
)

#figure(
  table(
    columns: (1.2fr, 1.3fr, 1.3fr, 1.3fr, 1.3fr),
    [*Tamanho do Arquivo*],
    [*Base Sequencial*],
    [*V1 (Base OMP 4t)*],
    [*V2 (Novo Seq)*],
    [*V3 (Novo OMP 4t)*],

    [Base 1x (`4,5 KB`)],
    [0,000030 s #linebreak() $plus.minus$ 0,000002 s],
    [0,000142 s #linebreak() $plus.minus$ 0,000006 s],
    [0,000032 s #linebreak() $plus.minus$ 0,000002 s],
    [0,000091 s #linebreak() $plus.minus$ 0,000006 s],

    [1.000x (`4,4 MB`)],
    [0,006564 s #linebreak() $plus.minus$ 0,000122 s],
    [0,001958 s #linebreak() $plus.minus$ 0,000094 s],
    [0,000978 s #linebreak() $plus.minus$ 0,000004 s],
    [0,000661 s #linebreak() $plus.minus$ 0,000057 s],

    [100.000x (`440 MB`)],
    [0,643694 s #linebreak() $plus.minus$ 0,004928 s],
    [0,180033 s #linebreak() $plus.minus$ 0,004206 s],
    [0,075525 s #linebreak() $plus.minus$ 0,000698 s],
    [0,034567 s #linebreak() $plus.minus$ 0,000397 s],

    [200.000x (`880 MB`)],
    [1,289812 s #linebreak() $plus.minus$ 0,007470 s],
    [0,359335 s #linebreak() $plus.minus$ 0,005319 s],
    [0,148867 s #linebreak() $plus.minus$ 0,001678 s],
    [*0,066253 s* #linebreak() $plus.minus$ 0,000517 s],
  ),
  caption: [Média aritmética e desvio padrão de 10 execuções para cada tamanho de arquivo (4 threads nas versões paralelas).],
)

== Análise do Speedup Global por Tamanho de Arquivo (Relativo à Base Sequencial)
- *Para arquivos pequenos (Base 1x):* O tempo de execução é dominado pela sobrecarga de criação de threads e inicialização do runtime OpenMP, resultando em tempo ligeiramente superior nas versões paralelas.
- *Para arquivos intermediários (1.000x):* A nova versão paralela (V3) atinge *9,93x* de aceleração em relação à base sequencial, já combinando ganhos de algoritmo e concorrência.
- *Para arquivos volumosos (100.000x e 200.000x):*
  - A *Versão 1* atinge *3,59x* de speedup, refletindo uma eficiência de 89,7% sobre 4 núcleos físicos.
  - A *Versão 2* sequencial atinge *8,66x* de speedup apenas por meio da substituição da biblioteca `stdio` pelo uso de memória virtual (`mmap`), descarte rápido de linhas e #raw("memchr", lang: "c").
  - A *Versão 3* paralela atinge *19,47x de aceleração global*, processando *880 MB de texto genômico em apenas 66 milissegundos*.

== 2. Variação do Número de Threads no Maior Arquivo (`arquivo2-0x200000`)

Os gráficos a seguir apresentam a evolução do tempo de execução (com barras de erro de desvio padrão) e do speedup em função do número de threads (1, 2, 4 e 8) no arquivo de 880 MB.

#let threads_x = (1, 2, 4, 8)
#let t_v1_th = (1.296278, 0.709888, 0.362206, 0.232001)
#let e_v1_th = (0.005133, 0.007658, 0.006812, 0.003527)
#let t_v3_th = (0.152544, 0.094395, 0.067012, 0.065199)
#let e_v3_th = (0.001697, 0.000579, 0.000544, 0.000758)

#let sp_v1_th = (1.00, 1.82, 3.56, 5.56)
#let sp_v3_th = (8.46, 13.66, 19.25, 19.78)

#figure(
  grid(
    columns: (1fr, 1fr),
    gutter: 1em,
    lq.diagram(
      width: 100%,
      height: 5.5cm,
      ylim: (0, 1.45),
      xlabel: [Número de Threads],
      ylabel: [Tempo Médio (s)],
      legend: (position: top + right),
      xaxis: (ticks: threads_x, subticks: none),
      lq.plot(
        threads_x,
        t_v1_th,
        yerr: e_v1_th,
        color: c_v1,
        stroke: 1.5pt,
        mark: "o",
        label: [V1 (Base OMP)],
      ),
      lq.plot(
        threads_x,
        t_v3_th,
        yerr: e_v3_th,
        color: c_v3,
        stroke: 1.5pt,
        mark: "s",
        label: [V3 (Novo OMP)],
      ),
    ),
    lq.diagram(
      width: 100%,
      height: 5.5cm,
      ylim: (0, 22),
      xlabel: [Número de Threads],
      ylabel: [Speedup],
      legend: (position: horizon + right),
      xaxis: (ticks: threads_x, subticks: none),
      lq.plot(
        threads_x,
        sp_v1_th,
        color: c_v1,
        stroke: 1.5pt,
        mark: "o",
        label: [V1 (Base OMP)],
      ),
      lq.plot(
        threads_x,
        sp_v3_th,
        color: c_v3,
        stroke: 1.5pt,
        mark: "s",
        label: [V3 (Novo OMP)],
      ),
    ),
  ),
  caption: [Tempo médio de execução (com barras de erro) e speedup em relação à versão Base Sequencial variando o número de threads no arquivo 200.000x (880 MB).],
)

#figure(
  table(
    columns: (1.2fr, 1.4fr, 1.4fr, 1fr, 1fr),
    [*Threads*],
    [*Tempo Médio (V1)*],
    [*Tempo Médio (V3)*],
    [*Speedup V1*],
    [*Speedup V3*],

    [1 thread],
    [1,296278 s ($plus.minus$ 0,0051 s)],
    [0,152544 s ($plus.minus$ 0,0017 s)],
    [1,00x],
    [8,46x],

    [2 threads],
    [0,709888 s ($plus.minus$ 0,0077 s)],
    [0,094395 s ($plus.minus$ 0,0006 s)],
    [1,82x],
    [13,66x],

    [4 threads],
    [0,362206 s ($plus.minus$ 0,0068 s)],
    [0,067012 s ($plus.minus$ 0,0005 s)],
    [3,56x],
    [19,25x],

    [8 threads],
    [0,232001 s ($plus.minus$ 0,0035 s)],
    [*0,065199 s* ($plus.minus$ 0,0008 s)],
    [5,56x],
    [*19,78x*],
  ),
  caption: [Tempos médios, desvios padrões (10 execuções) e speedups das versões V1 e V3 em relação à versão Base Sequencial no arquivo de 880 MB.],
)

== Análise de Escalabilidade e Limite do Barramento de Memória
1. *Escalabilidade da Versão 1:* Como a Versão 1 gasta muito tempo em processamento na CPU com chamadas de biblioteca e análise de strings linha a linha, ela se beneficia continuamente do aumento de threads, escalando de 1,30 s (1 thread) para 0,23 s (8 threads, speedup de 5,56x).
2. *Comportamento da Versão 3:*
  - A Versão 3 escala de forma expressiva de 1 para 4 threads (de 152 ms para 67 ms, ganho de 2,28x).
  - Entre 4 e 8 threads, o tempo atinge um patamar estável em torno de *65 milissegundos*.
  - *Explicação Arquitetural:* Processar 880 MB em 65 ms equivale a uma taxa de transferência de aproximadamente *13,5 GB/s*. Nesse regime, a aplicação atingiu o limite físico do barramento da memória RAM. A partir desse ponto, o gargalo deixa de ser capacidade computacional da CPU e torna-se a taxa máxima com que a controladora de memória consegue alimentar os núcleos com dados da RAM.

= Conclusão

O projeto demonstrou que ganhos de ordem de grandeza em Computação de Alto Desempenho não decorrem unicamente da paralelização de laços, mas principalmente da reformulação do acesso aos dados:

- A paralelização direta da solução fornecida (Versão 1) obteve acelerações lineares sólidas (cerca de 3,6x com 4 threads e 5,6x com 8 threads), mas permaneceu limitada pelos gargalos de E/S síncrona do `stdio`.
- A substituição das funções do `stdio` pelo uso de memória virtual com #raw("mmap", lang: "c"), readahead via #raw("madvise", lang: "c") e descarte rápido de linhas com #raw("memchr", lang: "c") (Versão 2) proporcionou uma aceleração de *8,7x sequencialmente*, superando com folga o código paralelo da Versão 1 executando em 8 threads.
- A união dessas duas frentes na Versão 3 consolidou um *speedup global de 19,8x*, processando *880 MB de genoma em apenas 65 milissegundos* e garantindo 100% de precisão nos testes de borda e não sobreposição.

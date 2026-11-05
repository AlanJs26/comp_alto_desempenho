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
  = Processamento com Tasks em OpenMP: Estruturas Dinâmicas e Divisão e Conquista\
  #text(size: 13pt)[Aula 7]

  \
]

#show raw.where(block: false, lang: "c"): it => box(
  fill: gray.transparentize(80%),
  inset: 2pt,
  radius: 20%,
  it,
)


= Conceitos Teóricos: O Modelo de Tasks do OpenMP

A especificação OpenMP introduziu a construção de *Tasks* (#raw("#pragma omp task", lang: "c")) para atender padrões de paralelismo não adequados a laços estáticos (#raw("#pragma omp for", lang: "c")), tais como percursos em estruturas de dados dinâmicas (listas encadeadas, árvores, grafos) e algoritmos recursivos de divisão e conquista:

- *Definição de Task Explícita (#raw("#pragma omp task", lang: "c"))*: Quando uma thread do grupo encontra a diretiva #raw("task", lang: "c"), ela empacota o bloco de código correspondente com seu contexto de dados (#raw("shared", lang: "c") ou #raw("firstprivate", lang: "c")) e o submete a uma fila de execução. Qualquer thread disponível no pool do OpenMP pode retirar essa tarefa e executá-la de forma assíncrona.
- *Padrão Produtor-Consumidor com #raw("single", lang: "c")*: Em estruturas encadeadas, uma única thread (#raw("#pragma omp single", lang: "c")) percorre os ponteiros sequencialmente e atua como geradora de tarefas, enquanto as demais threads do time executam as tarefas geradas em paralelo à medida que ficam disponíveis.
- *Barreira de Sincronização de Tasks (#raw("#pragma omp taskwait", lang: "c"))*: Suspende a thread corrente até que todas as tarefas filhas geradas por ela no contexto atual tenham concluído sua execução. É fundamental em algoritmos recursivos antes de combinar resultados parciais.

= Exercício 1: #text(size: 15pt)[Processamento Paralelo de Lista Ligada com Tasks]

== Análise do Problema e Estratégia de Paralelização
No programa sequencial fornecido (`exemplo-lista-ligada.c`), uma lista simplesmente encadeada de #raw("n = 10", lang: "c") elementos armazena cargas computacionais variáveis no campo #raw("lista->a", lang: "c"). O programa sequencial percorre a lista e, para cada nó, executa um processamento intensivo de três laços aninhados sobre uma matriz `1000 x 1000`, acumulando o valor #raw("a[999][999]", lang: "c") na variável global #raw("b", lang: "c") via módulo 1000.

Por se tratar de uma lista ligada cujos endereços são conhecidos apenas dinamicamente via ponteiro (#raw("lista->proximo", lang: "c")), laços paralelos convencionais (#raw("#pragma omp for", lang: "c")) não são aplicáveis diretamente sem converter previamente a lista em um vetor de nós.

A paralelização com *OpenMP tasks* resolve esse problema com clareza:
- A região paralela é instanciada com 4 threads: #raw("#pragma omp parallel num_threads(4)", lang: "c").
- Uma única thread (#raw("#pragma omp single", lang: "c")) percorre a lista através do laço #raw("while (prox)", lang: "c").
- A cada nó visitado, instancia-se uma tarefa com #raw("#pragma omp task firstprivate(curr)", lang: "c").
- Cada tarefa aloca dinamicamente sua própria matriz auxiliar de cálculo para evitar contenção de memória ou estouro de pilha (stack overflow), computa o valor característico e acumula o resultado na variável compartilhada #raw("b", lang: "c") protegida por uma seção crítica (#raw("#pragma omp critical", lang: "c")).
- A sincronização implícita ao término do bloco #raw("#pragma omp single", lang: "c") garante que todas as tarefas sejam finalizadas antes da medição final do tempo.

== Código Desenvolvido (`exercicio1.c`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include <omp.h>
#include <sys/time.h>
#include "mede_time.h"

#define n 10

typedef struct {
  int a;
  int *proximo;
} tipo_lista;

tipo_lista *lista;
tipo_lista *lista_first;

void inicia(int size) {
  int i;
  tipo_lista *lista_anterior;
  lista = (tipo_lista *)malloc(sizeof(tipo_lista));
  lista->a = 1;
  lista_first = lista;

  for (i = 1; i < size; i++) {
    lista_anterior = lista;
    lista = (tipo_lista *)malloc(sizeof(tipo_lista));
    lista->a = (i % 5) + 1000;
    lista_anterior->proximo = (int *)lista;
  }
  lista->proximo = (int *)0;
}

int main() {
  int b = 0;
  inicia(n);

  TIMER_CLEAR;
  TIMER_START;

  #pragma omp parallel num_threads(4)
  {
    #pragma omp single
    {
      tipo_lista *prox = lista_first;
      while (prox) {
        tipo_lista *curr = prox;
        #pragma omp task firstprivate(curr)
        {
          int (*a)[1000] = (int (*)[1000])malloc(sizeof(int[1000][1000]));
          int i, j, k, x;
          x = 0;
          for (i = 1; i < 1000; i++) {
            for (j = 0; j < 1000; j++) {
              for (k = 0; k < curr->a; k++) {
                x = x * 2 + 1;
                a[i][j] = x + i * 2 + j * 3;
              }
            }
          }
          int val = a[999][999];
          free(a);

          #pragma omp critical
          {
            b = (b + val) % 1000;
          }
        }
        prox = (tipo_lista *)curr->proximo;
      }
    }
  }

  TIMER_STOP;
  printf("TEMPO: %f\n", TIMER_ELAPSED);
  printf("b=%d\n", b);
  printf("FIM MAIN\n");

  return 0;
}
```

== Resultado de Execução
#codly(zebra-fill: none)
#let saida_ex1 = read("saida-ex1.txt")
#raw(saida_ex1, block: true, lang: "saída")

#info(title: [Análise Exercício 1])[
  O valor resultante #raw("b = 940", lang: "c") é igual ao obtido pelo programa sequencial de referência. Enquanto a versão sequencial precisou de aproximadamente *3,82s*, a versão com 4 threads e OpenMP tasks completou o processamento em *1,32s*, alcançando um speedup de aproximadamente *2,89x*, demonstrando excelente balanceamento e aproveitamento das threads.
]

= Exercício 2: #text(size: 15pt)[Merge Sort Paralelo com Tasks]

== Análise do Algoritmo e Estratégia de Paralelização
O algoritmo Merge Sort é um clássico exemplo de divisão e conquista:
1. Divide o vetor recursivamente em duas metades disjuntas: `[p, q)` e `[q, r)`, com #raw("q = (p + r) / 2", lang: "c").
2. Ordena cada uma das metades independentemente.
3. Mescla as duas metades ordenadas por meio da rotina #raw("intercala(...)", lang: "c").

Como as duas metades operam sobre regiões totalmente desarticuladas da memória do vetor #raw("v", lang: "c"), ambas as chamadas recursivas são independentes e podem ser executadas como tasks concorrentes.


Para obter uma implementação direta com tasks:
- *Paralelismo Recursivo com #raw("task", lang: "c") e #raw("taskwait", lang: "c")*:
  - A partição esquerda e a partição direita são disparadas recursivamente como tarefas assíncronas com #raw("#pragma omp task shared(arr)", lang: "c") a cada divisão.
  - Antes de invocar a rotina de intercalação #raw("intercala(p, q, r, arr)", lang: "c"), a thread executa #raw("#pragma omp taskwait", lang: "c"), garantindo que ambas as metades estejam totalmente ordenadas.
- *Alocação Segura na Intercalação*:
  - Na versão sequencial original, a função #raw("intercala(...)", lang: "c") alocava estaticamente #raw("int v_aux[2000000]", lang: "c") na pilha (8 MB). Em ambiente multithread, isso provocaria estouro do limite de pilha das threads OpenMP. Foi adotada a alocação dinâmica do vetor temporário estritamente no tamanho da partição atual (#raw("len = r - p", lang: "c")), liberando-o imediatamente ao término da mesclagem.

== Código Desenvolvido (`exercicio2.c`)

#codly(zebra-fill: luma(245))
```c
#include <stdio.h>
#include <stdlib.h>
#include <omp.h>
#include "mede_time.h"

int n;
int v[2000000];

void inicia_vetor(int n) {
  int i;
  for (i = 0; i < n; i++) {
    v[i] = random() % 2000000;
  }
}

void intercala(int p, int q, int r, int arr[]) {
  int i, j, k;
  int len = r - p;
  int *v_aux = (int *)malloc(len * sizeof(int));
  i = p; j = q; k = 0;

  while (i < q && j < r) {
    if (arr[i] <= arr[j])
      v_aux[k++] = arr[i++];
    else
      v_aux[k++] = arr[j++];
  }

  while (i < q) v_aux[k++] = arr[i++];
  while (j < r) v_aux[k++] = arr[j++];

  for (i = p; i < r; i++) arr[i] = v_aux[i - p];
  free(v_aux);
}

void merge_sort(int p, int r, int arr[]) {
  int q;
  if (p < r - 1) {
    q = (p + r) / 2;

    #pragma omp task shared(arr)
    merge_sort(p, q, arr);

    #pragma omp task shared(arr)
    merge_sort(q, r, arr);

    #pragma omp taskwait
    intercala(p, q, r, arr);
  }
}

int main(int argc, char **argv) {
  int i;
  if (argc > 1) {
    n = atoi(argv[1]);
  } else {
    printf("n: ");
    if (scanf("%d", &n) != 1) n = 100000;
  }
  printf("n=%d\n", n);
  inicia_vetor(n);

  int print_limit = (n < 20) ? n : 20;
  for (i = 0; i < print_limit; i++) printf("%d ", v[i]);
  if (n > print_limit) printf("...");
  printf("\n");

  TIMER_CLEAR;
  TIMER_START;

  #pragma omp parallel num_threads(4)
  {
    #pragma omp single
    {
      merge_sort(0, n, v);
    }
  }

  TIMER_STOP;

  for (i = 0; i < print_limit; i++) printf("%d ", v[i]);
  if (n > print_limit) printf("...");
  printf("\n");
  printf("TEMPO=%f\n", TIMER_ELAPSED);

  return 0;
}
```

== Resultado de Execução
#codly(zebra-fill: none)
#let saida_ex2 = read("saida-ex2.txt")
#raw(saida_ex2, block: true, lang: "saída")

#info(title: [Análise Exercício 2])[
  A ordenação de 100.000 elementos com criação recursiva de tasks foi executada em *0,0403s* com 4 threads, confirmando a correta sincronização via #raw("#pragma omp taskwait", lang: "c") e a ordenação completa do vetor.
]

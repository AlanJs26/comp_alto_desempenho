#include "mede_time.h"
#include <omp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>

#define SIZE 100
#define MAX_LINHAS_arquivo1 1000
#define NOME_ARQ_SIZE 50
#define TRUE 1
#define FALSE 0

char sequencia_busca[MAX_LINHAS_arquivo1][SIZE];
int size_sequencia_busca;

int busca_linha(FILE *f, long *i_seq, long i_linha_seq_busca) {
  char buff[SIZE];
  int achou_linha, i;
  int size_seq;
  int size_sequencia_busca;
  size_sequencia_busca = strlen(sequencia_busca[i_linha_seq_busca]);

  if (fgets(buff, SIZE, f) == NULL) {
    return FALSE;
  }

  size_seq = strlen(buff);
  *i_seq = *i_seq + size_seq;
  achou_linha = FALSE;

  if (size_sequencia_busca == size_seq) {
    achou_linha = TRUE;
    for (i = 0; i < (size_sequencia_busca - 1); i++) {
      if (sequencia_busca[i_linha_seq_busca][i] != buff[i]) {
        achou_linha = FALSE;
        break;
      }
    }
  }
  return achou_linha;
}

int main(int argc, char *argv[]) {
  char arq1[NOME_ARQ_SIZE];
  char arq2[NOME_ARQ_SIZE];
  long ocorrencias = 0;
  long arq1_size, arq2_size;
  long linha;
  int num_threads = 4;
  FILE *f1, *f2;

  TIMER_CLEAR;

  if (argc >= 3) {
    strncpy(arq1, argv[1], NOME_ARQ_SIZE - 1);
    strncpy(arq2, argv[2], NOME_ARQ_SIZE - 1);
    arq1[NOME_ARQ_SIZE - 1] = '\0';
    arq2[NOME_ARQ_SIZE - 1] = '\0';
    if (argc >= 4) {
      num_threads = atoi(argv[3]);
    }
  } else {
    printf("Digite o nome do arquivo 1 (seqs a serem buscadas): ");
    if (scanf("%49s", arq1) != 1)
      exit(1);
    printf("Digite o nome do arquivo 2 (em que as seqs serao buscadas): ");
    if (scanf("%49s", arq2) != 1)
      exit(1);
  }

  if (num_threads <= 0)
    num_threads = 4;

  f1 = fopen(arq1, "r");
  f2 = fopen(arq2, "r");

  if (f1 == NULL) {
    printf("Arquivo 1 nao encontrado\n");
    exit(1);
  }
  if (f2 == NULL) {
    printf("Arquivo 2 nao encontrado\n");
    exit(1);
  }

  TIMER_START;
  printf("INICIO (OpenMP com %d threads)\n", num_threads);
  fflush(stdout);

  fseek(f2, 0L, SEEK_END);
  arq2_size = ftell(f2);
  fseek(f2, 0L, SEEK_SET);

  fseek(f1, 0L, SEEK_END);
  arq1_size = ftell(f1);
  fseek(f1, 0L, SEEK_SET);

  linha = 0;
  while (!feof(f1)) {
    if (fgets(sequencia_busca[linha], SIZE, f1) != NULL) {
      linha++;
    }
  }
  fclose(f1);

  /* Calculo das fronteiras alinhadas a quebras de linha para cada thread */
  long *start_pos = (long *)malloc((num_threads + 1) * sizeof(long));
  start_pos[0] = 0;

  for (int t = 1; t < num_threads; t++) {
    long target = t * (arq2_size / num_threads);
    fseek(f2, target - 1, SEEK_SET);
    int prev_c = fgetc(f2);
    if (prev_c == '\n') {
      start_pos[t] = target;
    } else {
      int c;
      while ((c = fgetc(f2)) != EOF && c != '\n')
        ;
      start_pos[t] = ftell(f2);
    }
  }
  start_pos[num_threads] = arq2_size;
  fclose(f2);

#pragma omp parallel num_threads(num_threads) reduction(+ : ocorrencias)
  {
    int tid = omp_get_thread_num();
    FILE *my_f2 = fopen(arq2, "r");
    if (my_f2 == NULL) {
      fprintf(stderr, "Erro ao abrir arquivo na thread %d\n", tid);
      exit(1);
    }

    long i_seq = start_pos[tid];
    long end_pos = start_pos[tid + 1];
    fseek(my_f2, i_seq, SEEK_SET);

    while (i_seq < end_pos) {
      int achou = TRUE;
      long linha_seq_busca = 0;
      int primeira_seq = FALSE;
      long i_seq_segunda = 0;

      while ((linha_seq_busca < linha) && (i_seq < arq2_size)) {
        if ((achou = busca_linha(my_f2, &i_seq, linha_seq_busca)) == FALSE) {
          break;
        } else if (primeira_seq == FALSE) {
          primeira_seq = TRUE;
          i_seq_segunda = i_seq;
        }
        linha_seq_busca++;
      }

      if ((achou == TRUE) && (linha_seq_busca > linha - 1)) {
        ocorrencias++;
      } else if (primeira_seq == TRUE) {
        i_seq = i_seq_segunda;
        fseek(my_f2, i_seq, SEEK_SET);
      }
    }

    fclose(my_f2);
  }

  free(start_pos);

  TIMER_STOP;
  printf("Tempo: %f \n", TIMER_ELAPSED);
  printf("=======================================\n");
  printf("Total de ocorrencias = %ld\n", ocorrencias);
  printf("=======================================\n");

  return 0;
}

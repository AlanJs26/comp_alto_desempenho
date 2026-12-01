#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <omp.h>
#include <sys/time.h>
#include "mede_time.h"

#define SIZE 100 
#define MAX_LINHAS_arquivo1 1000
#define NOME_ARQ_SIZE   50
#define TRUE 1 
#define FALSE 0

char sequencia_busca[MAX_LINHAS_arquivo1][SIZE];
size_t pat_len[MAX_LINHAS_arquivo1];
char pat_first[MAX_LINHAS_arquivo1];
long n_linhas = 0;

int main(int argc, char *argv[])
{
    char arq1[NOME_ARQ_SIZE];
    char arq2[NOME_ARQ_SIZE];
    long ocorrencias = 0;
    FILE *f1;
    int fd2;
    struct stat st;
    size_t arq2_size;
    const char *text;
    int num_threads = 4;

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
        if (scanf("%49s", arq1) != 1) exit(1);
        printf("Digite o nome do arquivo 2 (em que as seqs serao buscadas): ");
        if (scanf("%49s", arq2) != 1) exit(1);
    }

    if (num_threads <= 0) num_threads = 4;

    f1 = fopen(arq1, "r");
    if (f1 == NULL) {
        printf("Arquivo 1 nao encontrado\n");
        exit(1);
    }

    fd2 = open(arq2, O_RDONLY);
    if (fd2 < 0) {
        printf("Arquivo 2 nao encontrado\n");
        fclose(f1);
        exit(1);
    }

    if (fstat(fd2, &st) < 0) {
        perror("fstat");
        fclose(f1);
        close(fd2);
        exit(1);
    }
    arq2_size = (size_t)st.st_size;

    TIMER_START;
    printf("INICIO (Nova Versao Paralela - mmap + SIMD + OpenMP com %d threads)\n", num_threads);
    fflush(stdout);

    /* 1. Leitura e pre-computacao dos metadados do padrao (arquivo1) */
    n_linhas = 0;
    while (!feof(f1)) {
        if (fgets(sequencia_busca[n_linhas], SIZE, f1) != NULL) {
            pat_len[n_linhas] = strlen(sequencia_busca[n_linhas]);
            pat_first[n_linhas] = sequencia_busca[n_linhas][0];
            n_linhas++;
        }
    }
    fclose(f1);

    if (arq2_size == 0 || n_linhas == 0) {
        TIMER_STOP;
        printf("Tempo: %f \n", TIMER_ELAPSED);
        printf("=======================================\n");
        printf("Total de ocorrencias = %ld\n", ocorrencias);
        printf("=======================================\n");
        close(fd2);
        return 0;
    }

    /* 2. Mapeamento unico do arquivo em memoria virtual compartilhada */
    text = (const char *)mmap(NULL, arq2_size, PROT_READ, MAP_SHARED | MAP_POPULATE, fd2, 0);
    if (text == MAP_FAILED) {
        perror("mmap");
        close(fd2);
        exit(1);
    }
    close(fd2);

    /* Ativa o mecanismo de leitura antecipada agressiva (readahead) */
    madvise((void *)text, arq2_size, MADV_SEQUENTIAL | MADV_WILLNEED);

    /* 3. Calculo das fronteiras alinhadas a quebras de linha para cada thread */
    const char **start_ptr = (const char **)malloc((num_threads + 1) * sizeof(const char *));
    start_ptr[0] = text;

    for (int t = 1; t < num_threads; t++) {
        size_t target_offset = t * (arq2_size / num_threads);
        if (text[target_offset - 1] == '\n') {
            start_ptr[t] = text + target_offset;
        } else {
            const char *nl = (const char *)memchr(text + target_offset, '\n', text + arq2_size - (text + target_offset));
            start_ptr[t] = nl ? nl + 1 : text + arq2_size;
        }
    }
    start_ptr[num_threads] = text + arq2_size;

    const char *end_text = text + arq2_size;
    ocorrencias = 0;

    /* 4. Regiao Paralela OpenMP com reducao de ocorrencias */
    #pragma omp parallel num_threads(num_threads) reduction(+:ocorrencias)
    {
        int tid = omp_get_thread_num();
        const char *p = start_ptr[tid];
        const char *limit = start_ptr[tid + 1];

        while (p < limit) {
            /* Filtro 1 (O(1)): Se primeiro caractere diverge, salta ate a proxima quebra de linha */
            if (*p != pat_first[0]) {
                const char *nl = (const char *)memchr(p, '\n', limit - p);
                if (!nl) {
                    /* Se nao encontrou '\n' antes de 'limit', consome a linha ate o fim real */
                    nl = (const char *)memchr(p, '\n', end_text - p);
                    if (!nl) break;
                    p = nl + 1;
                    break;
                }
                p = nl + 1;
                continue;
            }

            /* Candidato iniciado em 'cand_start' dentro do bloco desta thread */
            const char *cand_start = p;
            int match = 1;
            const char *cur = p;

            for (int l = 0; l < n_linhas; l++) {
                const char *nl = (const char *)memchr(cur, '\n', end_text - cur);
                size_t cur_len = nl ? (size_t)(nl - cur + 1) : (size_t)(end_text - cur);

                /* Filtro 2: Comprimento deve ser exatamente igual */
                if (cur_len != pat_len[l]) {
                    match = 0;
                    break;
                }

                /* Comparacao de conteudo da linha via SIMD memcmp */
                if (pat_len[l] > 1 && memcmp(cur, sequencia_busca[l], pat_len[l] - 1) != 0) {
                    match = 0;
                    break;
                }
                cur = nl ? nl + 1 : end_text;
            }

            if (match) {
                ocorrencias++;
                /* Regra de nao sobreposicao */
                p = cur;
            } else {
                /* Retrocesso instantaneo para a linha imediatamente seguinte */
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
    printf("=======================================\n");
    printf("Total de ocorrencias = %ld\n", ocorrencias);
    printf("=======================================\n");

    return 0;
}

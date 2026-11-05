#include <stdio.h>
#include <stdlib.h>
#include <omp.h>
#include "mede_time.h"

int A[1000][1000];

void init_matrix()
{
    int i, j;
    #pragma omp parallel for shared(A) private(i, j)
    for (i = 0; i < 1000; i++) {
        for (j = 0; j < 1000; j++) {
            A[i][j] = (2 * i - j) % 1000;
        }
    }
}

int busca(int x)
{
    int i, j;
    int ocorrencias = 0;
    #pragma omp parallel for shared(A, x) private(i, j) reduction(+:ocorrencias)
    for (i = 0; i < 1000; i++) {
        for (j = 0; j < 1000; j++) {
            if (A[i][j] == x) {
                ocorrencias++;
            }
        }
    }
    return ocorrencias;
}

int main(argc, argv)
int argc;
char **argv;
{
    int target, total;

    init_matrix();

    if (argc > 1) {
        target = atoi(argv[1]);
    } else {
        printf("Digite um valor para buscar na matriz [0-999]: ");
        fflush(stdout);
        if (scanf("%d", &target) != 1) {
            target = 15;
        }
    }

    TIMER_CLEAR;
    TIMER_START;
    total = busca(target);
    TIMER_STOP;

    printf("%d: %d\n", target, total);
    printf("Tempo OpenMP: %12.7f s\n", TIMER_ELAPSED);
    fflush(stdout);

    return 0;
}

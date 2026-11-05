#include <stdio.h>
#include <stdlib.h>
#include <omp.h>
#include "mede_time.h"

int n;
int v[2000000];

void inicia_vetor(int n)
{
    int i;
    for (i = 0; i < n; i++) {
        v[i] = random() % 2000000;
    }
}

void intercala(int p, int q, int r, int arr[])
{
    int i, j, k;
    int len = r - p;
    int *v_aux = (int *)malloc(len * sizeof(int));
    i = p;
    j = q;
    k = 0;

    while (i < q && j < r) {
        if (arr[i] <= arr[j])
            v_aux[k++] = arr[i++];
        else
            v_aux[k++] = arr[j++];
    }

    while (i < q) {
        v_aux[k++] = arr[i++];
    }

    while (j < r) {
        v_aux[k++] = arr[j++];
    }

    for (i = p; i < r; i++) {
        arr[i] = v_aux[i - p];
    }

    free(v_aux);
}

void merge_sort(int p, int r, int arr[])
{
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

int main(int argc, char **argv)
{
    int i;

    if (argc > 1) {
        n = atoi(argv[1]);
    } else {
        printf("n: ");
        if (scanf("%d", &n) != 1) {
            n = 100000;
        }
    }
    printf("n=%d\n", n);
    inicia_vetor(n);

    int print_limit = (n < 20) ? n : 20;

    for (i = 0; i < print_limit; i++) {
        printf("%d ", v[i]);
    }
    if (n > print_limit) {
        printf("...");
    }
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

    for (i = 0; i < print_limit; i++) {
        printf("%d ", v[i]);
    }
    if (n > print_limit) {
        printf("...");
    }
    printf("\n");
    printf("TEMPO=%f\n", TIMER_ELAPSED);

    return 0;
}

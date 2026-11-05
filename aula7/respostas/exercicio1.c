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

void inicia(int size)
{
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

int main()
{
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

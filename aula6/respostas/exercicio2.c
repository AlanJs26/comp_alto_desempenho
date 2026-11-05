#include <stdio.h>
#include <stdlib.h>
#include <omp.h>
#include <semaphore.h>
#include "mede_time.h"

#define size 20000

int A[size];
int B[size];
int C[size];

sem_t *sem_A;
sem_t *sem_B;

int main()
{
    int i, j;

    sem_A = (sem_t *)malloc(size * sizeof(sem_t));
    sem_B = (sem_t *)malloc(size * sizeof(sem_t));

    for (i = 0; i < size; i++) {
        sem_init(&sem_A[i], 0, 0);
        sem_init(&sem_B[i], 0, 0);
    }

    printf("INICIO\n");
    fflush(stdout);

    TIMER_CLEAR;
    TIMER_START;

    #pragma omp parallel sections num_threads(3)
    {
        #pragma omp section
        {
            int i1, j1;
            A[0] = 15;
            sem_post(&sem_A[0]);

            for (i1 = 1; i1 < size; i1++) {
                for (j1 = 0; j1 < size; j1++) {
                    A[i1] = (A[i1 - 1] + i1 * 3 + 15 + j1) % 1000;
                }
                sem_post(&sem_A[i1]);
            }
        }

        #pragma omp section
        {
            int i2, j2;
            B[0] = 1;
            sem_post(&sem_B[0]);

            for (i2 = 1; i2 < size; i2++) {
                sem_wait(&sem_A[i2 - 1]);
                for (j2 = 0; j2 < size; j2++) {
                    B[i2] = (B[i2 - 1] * 3 + A[i2 - 1] + j2) % 1000;
                }
                sem_post(&sem_B[i2]);
            }
        }

        #pragma omp section
        {
            int i3, j3;
            C[0] = 1;

            for (i3 = 1; i3 < size; i3++) {
                sem_wait(&sem_B[i3 - 1]);
                for (j3 = 0; j3 < size; j3++) {
                    C[i3] = (C[i3 - 1] + B[i3 - 1] * 2 + j3) % 1000;
                }
            }
        }
    }

    TIMER_STOP;

    for (i = 0; i < size; i++) {
        sem_destroy(&sem_A[i]);
        sem_destroy(&sem_B[i]);
    }
    free(sem_A);
    free(sem_B);

    printf("C[0]=%d  C[1]=%d  C[%d]=%d\n", C[0], C[1], (size - 1), C[size - 1]);
    printf("Tempo Pipeline OpenMP: %12.7f s\n", TIMER_ELAPSED);
    fflush(stdout);
    printf("FIM\n");

    return 0;
}

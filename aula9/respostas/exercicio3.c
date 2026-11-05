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

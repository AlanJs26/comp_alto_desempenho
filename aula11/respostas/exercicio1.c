#include <stdio.h>
#include <stdlib.h>
#include <omp.h>
#include <mpi.h>
#include "mede_time.h"

#define N 1000

double A[N][N], B[N][N], C[N][N], D[N][N], X[N][N], Y[N][N], Z[N][N];

void tarefa1()
{
    int i, j, k;
    MPI_Request req = MPI_REQUEST_NULL;
    MPI_Status status;

    printf("Tarefa 1\n");
    fflush(stdout);

    for (i = 0; i < N; i++) {
        for (j = 0; j < N; j++) {
            A[i][j] = 2 * i + j;
            B[i][j] = i + j;
            X[i][j] = 0;
        }
    }

    omp_set_num_threads(2);

    for (i = 0; i < N; i++) {
        #pragma omp parallel for private(j, k)
        for (j = 0; j < N; j++) {
            double sum = 0.0;
            for (k = 0; k < N; k++) {
                sum += A[i][k] * B[k][j];
            }
            X[i][j] = sum;
        }
        MPI_Wait(&req, &status);
        MPI_Isend(X[i], N, MPI_DOUBLE, 2, i, MPI_COMM_WORLD, &req);
    }
    MPI_Wait(&req, &status);

    printf("Tarefa 1  FIM\n");
    fflush(stdout);
}

void tarefa2()
{
    int i, j, k;
    MPI_Request req = MPI_REQUEST_NULL;
    MPI_Status status;

    printf("Tarefa 2\n");
    fflush(stdout);

    for (i = 0; i < N; i++) {
        for (j = 0; j < N; j++) {
            C[i][j] = i + j;
            D[i][j] = i + 2 * j;
            Y[i][j] = 0;
        }
    }

    omp_set_num_threads(2);

    for (i = 0; i < N; i++) {
        #pragma omp parallel for private(j, k)
        for (j = 0; j < N; j++) {
            double sum = 0.0;
            for (k = 0; k < N; k++) {
                sum += C[i][k] * D[k][j];
            }
            Y[i][j] = sum;
        }
        MPI_Wait(&req, &status);
        MPI_Isend(Y[i], N, MPI_DOUBLE, 2, i, MPI_COMM_WORLD, &req);
    }
    MPI_Wait(&req, &status);

    printf("Tarefa 2  FIM\n");
    fflush(stdout);
}

void tarefa3()
{
    int i, j;
    MPI_Status status;

    printf("Tarefa 3\n");
    fflush(stdout);

    omp_set_num_threads(2);

    for (i = 0; i < N; i++) {
        for (j = 0; j < N; j++) {
            Z[i][j] = 0;
        }
    }

    for (i = 0; i < N; i++) {
        MPI_Recv(X[i], N, MPI_DOUBLE, 0, i, MPI_COMM_WORLD, &status);
        MPI_Recv(Y[i], N, MPI_DOUBLE, 1, i, MPI_COMM_WORLD, &status);

        #pragma omp parallel for private(j)
        for (j = 0; j < N; j++) {
            Z[i][j] = X[i][j] + Y[i][j];
        }
    }

    printf("Z[0][0]=%f Z[300][400]=%f  Z[999][999]=%f\n", Z[0][0], Z[300][400], Z[999][999]);
    fflush(stdout);
    printf("FIM\n");
    fflush(stdout);
}

int main(int argc, char *argv[])
{
    int rank, n_nos, provided;

    MPI_Init_thread(&argc, &argv, MPI_THREAD_MULTIPLE, &provided);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &n_nos);

    if (n_nos != 3) {
        if (rank == 0) {
            fprintf(stderr, "Este programa deve ser executado com exatamente 3 processos.\n");
        }
        MPI_Finalize();
        return 1;
    }

    MPI_Barrier(MPI_COMM_WORLD);

    if (rank == 2) {
        TIMER_CLEAR;
        TIMER_START;
    }

    if (rank == 0) {
        tarefa1();
    } else if (rank == 1) {
        tarefa2();
    } else if (rank == 2) {
        tarefa3();
        TIMER_STOP;
        printf("TEMPO=%f\n", TIMER_ELAPSED);
        fflush(stdout);
    }

    MPI_Finalize();
    return 0;
}

#include <stdio.h>
#include <stdlib.h>
#include <sys/time.h>
#include <mpi.h>
#include "mede_time.h"

#define n 1000

static int X[n][n], Y[n][n], Z[n][n], W[n][n];

void tarefa1()
{
    int i, j, k;
    int bsize = n * (n * sizeof(int) + MPI_BSEND_OVERHEAD) + 1024;
    char *buf = (char *)malloc(bsize);
    MPI_Buffer_attach(buf, bsize);

    for (j = 0; j < n; j++) {
        X[0][j] = (n * 2 - j) % 10;
    }
    MPI_Bsend(X[0], n, MPI_INT, 3, 0, MPI_COMM_WORLD);

    for (i = 1; i < n; i++) {
        X[i][0] = (i * 2) % 10;
        for (j = 1; j < n; j++) {
            for (k = 0; k < n; k++) {
                X[i][j] = X[i][j - 1] * 3 - (X[i - 1][k] * (k + 4)) % 30;
            }
        }
        MPI_Bsend(X[i], n, MPI_INT, 3, i, MPI_COMM_WORLD);
    }

    printf("tarefa1 FIM\n");
    fflush(stdout);

    MPI_Buffer_detach(&buf, &bsize);
    free(buf);
}

void tarefa2()
{
    int i, j, k;
    int bsize = n * (n * sizeof(int) + MPI_BSEND_OVERHEAD) + 1024;
    char *buf = (char *)malloc(bsize);
    MPI_Buffer_attach(buf, bsize);

    for (j = 0; j < n; j++) {
        Y[0][j] = (n * 3 - j) % 15;
    }
    MPI_Bsend(Y[0], n, MPI_INT, 3, 0, MPI_COMM_WORLD);

    for (i = 1; i < n; i++) {
        for (j = 1; j < n; j++) {
            for (k = 0; k < n; k++) {
                Y[i][j] = Y[i][j - 1] * 4 - (Y[i - 1][k] * (k + 5)) % 50;
            }
        }
        MPI_Bsend(Y[i], n, MPI_INT, 3, i, MPI_COMM_WORLD);
    }

    printf("tarefa2 FIM\n");
    fflush(stdout);

    MPI_Buffer_detach(&buf, &bsize);
    free(buf);
}

void tarefa3()
{
    int i, j, k;
    int bsize = n * (n * sizeof(int) + MPI_BSEND_OVERHEAD) + 1024;
    char *buf = (char *)malloc(bsize);
    MPI_Buffer_attach(buf, bsize);

    for (j = 0; j < n; j++) {
        Z[0][j] = (n * 2 + j) % 20;
    }
    MPI_Bsend(Z[0], n, MPI_INT, 3, 0, MPI_COMM_WORLD);

    for (i = 1; i < n; i++) {
        for (j = 1; j < n; j++) {
            for (k = 0; k < n; k++) {
                Z[i][j] = Z[i][j - 1] * 2 - (Z[i - 1][k] * (k + 3)) % 40;
            }
        }
        MPI_Bsend(Z[i], n, MPI_INT, 3, i, MPI_COMM_WORLD);
    }

    printf("tarefa3 FIM\n");
    fflush(stdout);

    MPI_Buffer_detach(&buf, &bsize);
    free(buf);
}

void tarefa4()
{
    int i, j;
    int linha_X[n], linha_Y[n], linha_Z[n];
    MPI_Status status;

    for (i = 0; i < n; i++) {
        MPI_Recv(linha_X, n, MPI_INT, 0, i, MPI_COMM_WORLD, &status);
        MPI_Recv(linha_Y, n, MPI_INT, 1, i, MPI_COMM_WORLD, &status);
        MPI_Recv(linha_Z, n, MPI_INT, 2, i, MPI_COMM_WORLD, &status);

        for (j = 0; j < n; j++) {
            W[i][j] = linha_X[j] + linha_Y[j] + linha_Z[j];
        }
    }

    printf("tarefa4 W[0][0]=%d W[300][400]=%d  W[999][999]=%d\n", W[0][0], W[300][400], W[999][999]);
    fflush(stdout);
    printf("tarefa4 FIM\n");
    fflush(stdout);
}

int main(int argc, char *argv[])
{
    int rank, n_nos;

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &n_nos);

    MPI_Barrier(MPI_COMM_WORLD);

    if (rank == 3) {
        TIMER_CLEAR;
        TIMER_START;
    }

    if (rank == 0) {
        tarefa1();
    } else if (rank == 1) {
        tarefa2();
    } else if (rank == 2) {
        tarefa3();
    } else if (rank == 3) {
        tarefa4();
        TIMER_STOP;
        printf("TEMPO=%f\n", TIMER_ELAPSED);
        fflush(stdout);
    }

    MPI_Finalize();
    return 0;
}

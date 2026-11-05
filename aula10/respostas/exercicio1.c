#include <stdio.h>
#include <stdlib.h>
#include <sys/time.h>
#include <mpi.h>
#include "mede_time.h"

#define n 1000

static int X[n][n];
static int Y[n][n];
static int T[n][n];
static int W[n][n];

void tarefa1()
{
    int i, j, k;
    MPI_Request req = MPI_REQUEST_NULL;
    MPI_Status status;

    for (j = 0; j < n; j++) {
        X[0][j] = (n * 2 - j) % 10;
    }
    MPI_Isend(X[0], n, MPI_INT, 2, 0, MPI_COMM_WORLD, &req);

    for (i = 1; i < n; i++) {
        X[i][0] = (i * 2) % 10;
        for (j = 1; j < n; j++) {
            for (k = 0; k < n; k++) {
                X[i][j] = (X[i][j - 1] * 3 - (X[i - 1][k] * (k + 4)) % 30) % 100;
            }
        }
        MPI_Wait(&req, &status);
        MPI_Isend(X[i], n, MPI_INT, 2, i, MPI_COMM_WORLD, &req);
    }
    MPI_Wait(&req, &status);

    printf("tarefa1 FIM\n");
    fflush(stdout);
}

void tarefa2()
{
    int i, j, k;
    MPI_Request req = MPI_REQUEST_NULL;
    MPI_Status status;

    for (j = 0; j < n; j++) {
        Y[0][j] = (n * 3 - j) % 15;
    }
    MPI_Isend(Y[0], n, MPI_INT, 2, 0, MPI_COMM_WORLD, &req);

    for (i = 1; i < n; i++) {
        Y[i][0] = (i * 3) % 15;
        for (j = 1; j < n; j++) {
            for (k = 0; k < n; k++) {
                Y[i][j] = (Y[i][j - 1] * 4 - (Y[i - 1][k] * (k + 5)) % 50) % 100;
            }
        }
        MPI_Wait(&req, &status);
        MPI_Isend(Y[i], n, MPI_INT, 2, i, MPI_COMM_WORLD, &req);
    }
    MPI_Wait(&req, &status);

    printf("tarefa2 FIM\n");
    fflush(stdout);
}

void tarefa3()
{
    int i, j, k;
    int linha_X[2][n];
    int linha_Y[2][n];
    MPI_Request req_x, req_y;
    MPI_Status status;

    for (i = 0; i < n; i++) {
        for (j = 0; j < n; j++) {
            T[i][j] = (n * 3 - i + j) % 15;
        }
    }

    MPI_Irecv(linha_X[0], n, MPI_INT, 0, 0, MPI_COMM_WORLD, &req_x);
    MPI_Irecv(linha_Y[0], n, MPI_INT, 1, 0, MPI_COMM_WORLD, &req_y);

    for (i = 0; i < n; i++) {
        int cur = i % 2;
        int next = (i + 1) % 2;

        MPI_Wait(&req_x, &status);
        if (i + 1 < n) {
            MPI_Irecv(linha_X[next], n, MPI_INT, 0, i + 1, MPI_COMM_WORLD, &req_x);
        }

        for (j = 0; j < n; j++) {
            int soma = 0;
            for (k = 0; k < n; k++) {
                soma += linha_X[cur][k] * T[k][j];
            }
            W[i][j] = soma;
        }

        MPI_Wait(&req_y, &status);
        if (i + 1 < n) {
            MPI_Irecv(linha_Y[next], n, MPI_INT, 1, i + 1, MPI_COMM_WORLD, &req_y);
        }

        for (j = 0; j < n; j++) {
            W[i][j] += linha_Y[cur][j];
        }
    }

    printf("tarefa 3 W[0][0]=%d W[300][400]=%d  W[999][999]=%d\n", W[0][0], W[300][400], W[999][999]);
    fflush(stdout);
    printf("tarefa3 FIM\n");
    fflush(stdout);
}

int main(int argc, char *argv[])
{
    int rank, n_nos;

    MPI_Init(&argc, &argv);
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

#include <stdio.h>
#include <stdlib.h>
#include <sys/time.h>
#include <mpi.h>
#include "mede_time.h"

#define WORK_TAG 1
#define FIM_TAG 2
#define NUM_ITERACOES 50

static int tam[NUM_ITERACOES];
static int A[1200][1200], B[1200][1200], C[1200][1200];

int main(int argc, char *argv[])
{
    int rank, nprocs;
    MPI_Status status;

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &nprocs);

    if (rank == 0) {
        int iter_corrente = 0;
        int max_final = 0;
        int max_val;
        int i;

        TIMER_CLEAR;
        TIMER_START;

        for (i = 1; i < nprocs && iter_corrente < NUM_ITERACOES; i++) {
            MPI_Send(&iter_corrente, 1, MPI_INT, i, WORK_TAG, MPI_COMM_WORLD);
            iter_corrente++;
        }

        while (iter_corrente < NUM_ITERACOES) {
            MPI_Recv(&max_val, 1, MPI_INT, MPI_ANY_SOURCE, WORK_TAG, MPI_COMM_WORLD, &status);
            if (max_final < max_val) {
                max_final = max_val;
            }
            MPI_Send(&iter_corrente, 1, MPI_INT, status.MPI_SOURCE, WORK_TAG, MPI_COMM_WORLD);
            iter_corrente++;
        }

        for (i = 1; i < nprocs; i++) {
            MPI_Recv(&max_val, 1, MPI_INT, MPI_ANY_SOURCE, WORK_TAG, MPI_COMM_WORLD, &status);
            if (max_final < max_val) {
                max_final = max_val;
            }
        }

        for (i = 1; i < nprocs; i++) {
            MPI_Send(0, 0, MPI_INT, i, FIM_TAG, MPI_COMM_WORLD);
        }

        TIMER_STOP;
        printf("TEMPO : %12.7f\n", TIMER_ELAPSED);
        printf("MAXIMO FINAL=%d\n", max_final);
        fflush(stdout);
    } else {
        FILE *f = fopen("tamanho", "r");
        if (!f) {
            f = fopen("respostas/tamanho", "r");
        }
        if (!f) {
            f = fopen("../Códigos Aula 08/tamanho", "r");
        }
        if (!f) {
            fprintf(stderr, "Erro ao abrir arquivo tamanho no rank %d\n", rank);
            MPI_Abort(MPI_COMM_WORLD, 1);
        }
        if (fread(tam, sizeof(int), NUM_ITERACOES, f) != NUM_ITERACOES) {
            fprintf(stderr, "Erro ao ler dados do arquivo tamanho no rank %d\n", rank);
            fclose(f);
            MPI_Abort(MPI_COMM_WORLD, 1);
        }
        fclose(f);

        int iter;
        while (1) {
            MPI_Recv(&iter, 1, MPI_INT, 0, MPI_ANY_TAG, MPI_COMM_WORLD, &status);
            if (status.MPI_TAG == FIM_TAG) {
                break;
            }

            int tamanho_matriz = tam[iter];
            int i, j, k;

            for (i = 0; i < tamanho_matriz; i++) {
                for (j = 0; j < tamanho_matriz; j++) {
                    A[i][j] = 1;
                    B[i][j] = 1;
                    C[i][j] = 0;
                }
            }

            for (i = 0; i < tamanho_matriz; i++) {
                for (k = 0; k < tamanho_matriz; k++) {
                    for (j = 0; j < tamanho_matriz; j++) {
                        C[i][j] += A[i][k] * B[k][j];
                    }
                }
            }

            int max_local = 0;
            for (i = 0; i < tamanho_matriz; i++) {
                for (j = 0; j < tamanho_matriz; j++) {
                    if (max_local < C[i][j]) {
                        max_local = C[i][j];
                    }
                }
            }

            MPI_Send(&max_local, 1, MPI_INT, 0, WORK_TAG, MPI_COMM_WORLD);
        }
    }

    MPI_Finalize();
    return 0;
}

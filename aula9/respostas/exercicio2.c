#include <stdio.h>
#include <stdlib.h>
#include <sys/time.h>
#include <mpi.h>
#include "mede_time.h"

#define TAM 100000

static int V[TAM];

int busca(int *X, int numero)
{
    int i = 0, achou = 0, indice;

    while ((achou == 0) && (i < TAM)) {
        if (X[i] == numero) {
            achou = 1;
            indice = i;
        } else {
            i = i + 1;
        }
    }

    if (achou == 0) {
        indice = -1;
    }

    return indice;
}

int main(int argc, char *argv[])
{
    int rank, n_nos, i;
    int numero;
    int indice_local;
    int vet_ocorrencias[4];

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &n_nos);

    if (n_nos != 4) {
        if (rank == 0) {
            fprintf(stderr, "Este programa deve ser executado com exatamente 4 processos.\n");
        }
        MPI_Finalize();
        return 1;
    }

    if (rank == 0) {
        printf("Numero: ");
        fflush(stdout);
        if (scanf("%d", &numero) != 1) {
            numero = 5;
        }
    }

    TIMER_CLEAR;
    TIMER_START;

    MPI_Bcast(&numero, 1, MPI_INT, 0, MPI_COMM_WORLD);

    switch (rank) {
        case 0:
            for (i = 0; i < TAM; i++) V[i] = (i * 2 + 1) % 1000;
            break;
        case 1:
            for (i = 0; i < TAM; i++) V[i] = (i * 3 + 3) % 1000;
            break;
        case 2:
            for (i = 0; i < TAM; i++) V[i] = (i * 5 + 7) % 1000;
            break;
        case 3:
            for (i = 0; i < TAM; i++) V[i] = (i * 4 + 3) % 1000;
            break;
    }

    indice_local = busca(V, numero);

    MPI_Gather(&indice_local, 1, MPI_INT, vet_ocorrencias, 1, MPI_INT, 0, MPI_COMM_WORLD);

    if (rank == 0) {
        char nomes[4] = {'A', 'B', 'C', 'D'};
        for (i = 0; i < 4; i++) {
            if (vet_ocorrencias[i] == -1) {
                printf("MATRIZ %c  não achou\n", nomes[i]);
            } else {
                printf("MATRIZ %c   achou indice=%d\n", nomes[i], vet_ocorrencias[i]);
            }
        }
        TIMER_STOP;
        printf("TEMPO= %f\n", TIMER_ELAPSED);
        fflush(stdout);
    }

    MPI_Finalize();
    return 0;
}

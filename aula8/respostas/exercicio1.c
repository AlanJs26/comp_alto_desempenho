#include <stdio.h>
#include <stdlib.h>
#include <mpi.h>

int main(int argc, char *argv[])
{
    int n, n_nos, rank;
    MPI_Status status;
    int vetor[100000];
    int i, k, resto;
    int ocorrencias_parcial, ocorrencias_total, ocorrencias;
    int elemento = 0;

    MPI_Init(&argc, &argv);
    MPI_Comm_size(MPI_COMM_WORLD, &n_nos);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);

    n = 100000;
    k = n / n_nos;
    resto = n % n_nos;

    if (rank == 0) {
        if (argc > 1) {
            elemento = atoi(argv[1]);
        } else {
            printf("Digite o elemento a ser buscado: ");
            fflush(stdout);
            if (scanf("%d", &elemento) != 1) {
                MPI_Abort(MPI_COMM_WORLD, 1);
            }
        }

        for (i = 0; i < n; i++) {
            vetor[i] = (i * 3) % 100 + i % 150;
        }

        for (i = 1; i < n_nos; i++) {
            MPI_Send(&elemento, 1, MPI_INT, i, 9, MPI_COMM_WORLD);
            MPI_Send(&vetor[resto + k * i], k, MPI_INT, i, 10, MPI_COMM_WORLD);
        }
    } else {
        MPI_Recv(&elemento, 1, MPI_INT, 0, 9, MPI_COMM_WORLD, &status);
        MPI_Recv(vetor, k, MPI_INT, 0, 10, MPI_COMM_WORLD, &status);
    }

    ocorrencias_parcial = 0;
    int limite = (rank == 0) ? (k + resto) : k;
    for (i = 0; i < limite; i++) {
        if (vetor[i] == elemento) {
            ocorrencias_parcial++;
        }
    }

    if (rank == 0) {
        ocorrencias_total = ocorrencias_parcial;
        for (i = 1; i < n_nos; i++) {
            MPI_Recv(&ocorrencias, 1, MPI_INT, MPI_ANY_SOURCE, 11, MPI_COMM_WORLD, &status);
            ocorrencias_total += ocorrencias;
        }
        printf("Elemento buscado: %d\n", elemento);
        printf("Ocorrencias = %d\n", ocorrencias_total);
        fflush(stdout);
    } else {
        MPI_Send(&ocorrencias_parcial, 1, MPI_INT, 0, 11, MPI_COMM_WORLD);
    }

    MPI_Finalize();
    return 0;
}

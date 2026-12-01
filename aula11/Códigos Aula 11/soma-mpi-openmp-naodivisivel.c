// Exemplo de programa utilizando o MPI com o OpenMP
// Cada rank cria 4 threads, resultando num total de n*4 threads
//
// ETM:
// permite que N nao seja multiplo do numero de nos (n_nos)
// calcula tamanho do bloco por tarefa mpi e 
// tamanho total do vetor multiplo do numero de nos
//
// niveis de printf (depuracao)
// se argc=1 => imprime somente numero total de nos e resultado final
// se argc>1 => imprime tambem tamanho alocado do vetor
// se argc>2 => imprime somas parciais de cada tarefa MPI
// se argc>3 => imprime somas parciais para cada thread de cada tarefa MPI

#include <stdio.h>
#include <stdlib.h>
#include <omp.h>
#include <mpi.h>

#define n 1000

int main(int argc, char *argv[])
{
    int i, n_nos, rank;

    int *vetor;
    int bloco_tarefa;
    int tamanho_vetor;

    int soma_local;
    int soma_parcial;
    int soma_total;

    int provided;
    MPI_Init_thread(&argc, &argv, MPI_THREAD_MULTIPLE, &provided);
    MPI_Comm_size(MPI_COMM_WORLD, &n_nos);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);

    if (rank == 0) {
        printf("n_nos = %d\n",n_nos);
        fflush(stdout);
    }

    // aloca vetor do tamanho adequado (multiplo de n_nos)
    bloco_tarefa = n / n_nos;

    if (n % n_nos != 0) {
        // ajusta bloco se n nao eh multiplo de n_nos
        bloco_tarefa = bloco_tarefa + 1;
        tamanho_vetor = bloco_tarefa * n_nos;
        vetor = malloc(tamanho_vetor * sizeof(int));

        // debug: imprime tamanho do vetor alocado
        if (rank == 0 & argc>1) {
            printf ("alocacao vetor[%d]\n", tamanho_vetor);
            fflush(stdout);
        }
    }
    else {
        // n eh multiplo de n_nos (usar n)
        tamanho_vetor = n;
        vetor = malloc(tamanho_vetor * sizeof(int));

        // debug: imprime tamanho do vetor alocado
        if (rank == 0 & argc>1) {
            printf ("alocacao vetor[%d]\n", tamanho_vetor);
            fflush(stdout);
        }
    }
            
    // inicializa vetor
    if (rank == 0) {
        // inicia os n primeiros elementos
        for(i = 0; i < n; i++)
            vetor[i] = 1;
        // zera elementos adicionais
        for(i = n; i < tamanho_vetor; i++)
            vetor[i] = 0;
    }

    // Divisao do vetor com a chamada Scatter
    MPI_Scatter(vetor, bloco_tarefa, MPI_INT, vetor, bloco_tarefa, MPI_INT, 0, MPI_COMM_WORLD);
    
    // Calculo das somas parciais em cada rank com o OpenMP 
    omp_set_num_threads(4);

    #pragma omp parallel shared(vetor) private(i,soma_local) reduction(+:soma_parcial)
    {
        soma_parcial = 0;

        #pragma omp for
        for(i = 0; i < bloco_tarefa; i++)
            soma_parcial += vetor[i];


        // debug: imprime somas parciais de cada thread OpenMP das tarefas MPI
        if (argc>3) {
            printf ("MPI rank=%d OpenMP thread_id = %d: soma_parcial = %d\n",
                     rank, omp_get_thread_num(), soma_local);
            fflush(stdout);               
        }

    }
        
    // debug: imprime somas parciais das tarefas MPI
    if (argc>2) {
        printf("MPI rank %d: soma parcial = %d\n", rank, soma_parcial);
        fflush(stdout);               
    }

    // Uniao das somas parciais com a chamada Reduce    
    MPI_Reduce(&soma_parcial, &soma_total, 1, MPI_INT, MPI_SUM, 0, MPI_COMM_WORLD); 
        
    if(rank == 0) {
        printf("soma total = %d\n", soma_total);
        fflush(stdout);
    }

    MPI_Finalize();
    return 0;
}

// Exemplo de uso de barreira MPI_Barrier

#include <stdio.h>
#include <unistd.h>
#include <mpi.h>

int main(int argc, char *argv[])
{
	int	i,n,n_nos, rank;
	int vetor[1000];
	int soma;

	MPI_Init(&argc, &argv);
	MPI_Comm_size(MPI_COMM_WORLD, &n_nos);
	MPI_Comm_rank(MPI_COMM_WORLD, &rank);

	n = 1000;

	for(i = 0; i < n; i++)
		vetor[i] = i;

	if (rank == 0) 
		sleep(10); 
    
	soma = 0;

	for(i = 0; i < n; i++)
		soma += vetor[i];
        
	printf("rank=%d soma=%d\n",rank,soma);
	fflush(stdout);

	// Barreira para esperar todos os ranks
	MPI_Barrier(MPI_COMM_WORLD);
        
	printf("FIM rank=%d\n",rank);
	fflush(stdout);
	
	MPI_Finalize();
	return 0;
}
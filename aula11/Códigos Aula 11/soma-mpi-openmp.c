// Exemplo de programa utilizando o MPI com o OpenMP
// Cada rank cria 4 threads, resultando num total de n*4 threads

#include <stdio.h>
#include <omp.h>
#include <mpi.h>

#define n 1000

int main(int argc, char *argv[])
{
	int	i,n_nos, rank;
	int vetor[n];
	int soma;
	int soma_total;
        int provided;
        MPI_Init_thread(&argc, &argv,MPI_THREAD_MULTIPLE,&provided);
	MPI_Comm_size(MPI_COMM_WORLD, &n_nos);
	MPI_Comm_rank(MPI_COMM_WORLD, &rank);

	if (rank == 0){
		printf("n_nos = %d\n",n_nos);
		fflush(stdout);
          
		for(i = 0; i < n; i++)
			vetor[i] = 1;
	}

	// Divisao do vetor com a chamada Scatter
	MPI_Scatter(vetor,n/n_nos,MPI_INT,vetor,n/n_nos,MPI_INT,0,MPI_COMM_WORLD);
	
	// Calculo das somas parciais em cada rank com o OpenMP 
	omp_set_num_threads(4);

	#pragma omp parallel shared(vetor) private(i) reduction(+:soma)
	{
		soma = 0;

		#pragma omp for
		for(i = 0; i < n/n_nos; i++)
			soma += vetor[i];
	}
        

	// Uniao das somas parciais com a chamada Reduce    
	MPI_Reduce(&soma,&soma_total,1,MPI_INT,MPI_SUM,0,MPI_COMM_WORLD); 
        
	if(rank == 0){
		printf("rank = %d soma = %d\n",rank,soma_total);
		fflush(stdout);
	}

	MPI_Finalize();
	return 0;
}

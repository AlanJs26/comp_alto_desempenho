// Exemplo usando Irecv. Esta sendo simulado um processamento enquanto a recepcao dos dados nao finaliza. 
// Para simular uma transmissao em um momento posterior a chamada Irecv pelo receptor foi inserida uma chamada de sleep.

#include <stdio.h>
#include <unistd.h>
//#include <math.h>
#include <mpi.h>

double a[1000][1000];

int main(int argc, char *argv[])
{
	int	n,n_nos, rank;
	int i,j;
	double soma,soma_parcial;
	int flag;
	MPI_Status status;
	MPI_Request req;

	MPI_Init(&argc, &argv);
	MPI_Comm_size(MPI_COMM_WORLD, &n_nos);
	MPI_Comm_rank(MPI_COMM_WORLD, &rank);
        
	n = 1000;
        
	if(n_nos < 2){
		MPI_Finalize();
		return 0;
	}

	printf("INICIO\n");
	fflush(stdout);
            
//================= Divisao da matriz para todos os ranks ======================
	if(rank == 0){
		for(i = 0; i < n; i++)
			for(j = 0; j < n; j++)
				a[i][j] = 4;
              
		for(i = 1; i < n_nos; i++){
			printf("rank 0 antes de Send\n");
			fflush(stdout);

			sleep(1);
			MPI_Send(&a[0][0]+(n/n_nos*n*i),n/n_nos*n,MPI_DOUBLE,i,10,MPI_COMM_WORLD);

			printf("rank 0 apos Send\n");
			fflush(stdout); 
		}        
	}

	else{
		printf("rank=%d a[0][0]=%f\n",rank,a[0][0]);
		fflush(stdout);

		// Recepcao nao bloquante
        MPI_Irecv(a,n/n_nos*n,MPI_DOUBLE,0,10,MPI_COMM_WORLD,&req);
		
		printf("apos irecv\n");
		fflush(stdout);
        
        flag = 0;
        
        while(flag == 0){
			printf("rank=%d processando enquanto espera termino da recepcao\n",rank);
			fflush(stdout);
			
			usleep(4000);
           
            // A chamada Test seta a flag quando a mensagem for recebida
			MPI_Test(&req,&flag,&status);
		}

		printf("APOS TERMINO DA RECEPCAO rank=%d a[0][0]=%f\n",rank,a[0][0]);
		fflush(stdout);
	}
//==============================================================================

//================ Calculo das somas parciais em cada rank =====================  
	soma_parcial = 0;
        
	for(i = 0; i < n/n_nos; i++)
		for(j = 0; j < n; j++)
			soma_parcial += a[i][j];
        
	printf("rank=%d soma_parcial=%f\n",rank,soma_parcial);
	fflush(stdout);
//==============================================================================

//================= Recepcao das somas parciais no rank 0 ====================== 
	if(rank == 0){
		soma = soma_parcial;
           
		for(i = 1; i < n_nos; i++){
			MPI_Recv(&soma_parcial,1,MPI_DOUBLE,MPI_ANY_SOURCE,11,MPI_COMM_WORLD,&status);
			soma+=soma_parcial;
		}
           
		printf("RESULTADO=%f\n",soma);
		fflush(stdout); 
	}
        
	else
		MPI_Send(&soma_parcial,1,MPI_DOUBLE,0,11,MPI_COMM_WORLD);
//============================================================================= 

	MPI_Finalize();
	
	return 0;
}

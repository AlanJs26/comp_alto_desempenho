// Exercicio 1
// Entrada: numero pelo teclado
// Resultado: imprime o indice da primeira ocorrencia em cada matriz e a respectiva matriz

#include <stdio.h>
#include "mede_time.h"
#include <sys/time.h>
int A[100000], B[100000], C[100000], D[100000];

int busca(int *X, int numero)
{
	int i, achou, indice;
	
	i = 0;
	achou = 0;

	while((achou == 0) && (i < 100000)){

		if(X[i] == numero) {	
			achou = 1;
			indice = i;
  		}

		else 
			i = i + 1;
	}   
        
	if(achou == 0) 
		indice = -1;
	
	return(indice);
}

int main(int argc, char *argv[])
{
	int numero, i;
	int vet_ocorrencias[4];
	
	printf("Numero :");
	scanf("%d",&numero);
        TIMER_CLEAR;
	TIMER_START;
	for(i = 0; i < 100000; i++) {
		A[i] = (i*2+1)%1000;
		B[i] = (i*3+3)%1000;
		C[i] = (i*5+7)%1000;
		D[i] = (i*4+3)%1000;
	}
	vet_ocorrencias[0] = busca(A, numero);
	vet_ocorrencias[1] = busca(B, numero);
	vet_ocorrencias[2] = busca(C, numero);
	vet_ocorrencias[3] = busca(D, numero);
        
	for(i = 0; i < 4; i++){
		
		switch (i)
		{ 
			case 0: {
				if(vet_ocorrencias[0] == -1)
					printf("MATRIZ A  não achou\n");	
				else
					printf("MATRIZ A   achou indice=%d\n",vet_ocorrencias[0]);
				break;
			}

			case 1: {
				if(vet_ocorrencias[1] == -1) 
					printf("MATRIZ B  não achou\n");
				else 
					printf("MATRIZ B   achou indice=%d\n",vet_ocorrencias[1]);
				break;
			}

			case 2: {
				if(vet_ocorrencias[2] == -1) 
					printf("MATRIZ C  não achou\n");
				else 
					printf("MATRIZ C   achou indice=%d\n",vet_ocorrencias[2]);
				break;
			}

			case 3: {
				if(vet_ocorrencias[3] == -1) 
					printf("MATRIZ D  não achou\n");
				else 
					printf("MATRIZ D   achou indice=%d\n",vet_ocorrencias[3]);
				break;
			}
		}
	}
	TIMER_STOP;
	printf("TEMPO= %f\n",TIMER_ELAPSED);
	return 0;
}

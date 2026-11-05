#include <stdio.h>
#include <stdlib.h>
#include "mede_time.h"

int i;
int n;
int v[2000000];

void inicia_vetor(int n)
{ 
	int i;
	for(i = 0; i < n; i++) {
		v[i] = random()%2000000;
	}
}

void intercala(int p,int q,int r,int v[])
{
	int i,j,k;
	int v_aux[2000000];
	i=p;
	j=q;
	k=0;

	while(i < q && j < r){
		if (v[i] <= v[j]) 
			v_aux[k++] = v[i++];
		else 
			v_aux[k++] = v[j++];
	}

	while(i < q){
		v_aux[k++] = v[i++];
	}
	
	while (j<r){
		v_aux[k++] = v[j++];
	}

	for (i = p; i < r; i++)
		v[i] = v_aux[i-p];
}

void merge_sort(int p,int r,int v[])
{
	int q;
	if (p < r-1){
		q = (p+r)/2;
		merge_sort(p,q,v);
		merge_sort(q,r,v); 
		intercala(p,q,r,v);	
	}
}

void main()
{
	int i;
	printf("n:");	
	scanf("%d",&n);
	printf("n=%d\n",n); 
	inicia_vetor(n);
 
	for (i = 0; i < 1000; i++){
		printf("%d ",v[i]);
	}

	printf("\n");
        TIMER_CLEAR;
        TIMER_START;
	merge_sort(0,n,v);
        TIMER_STOP;
	for (i = 0; i < 1000; i++){
		printf("%d ",v[i]);
	}
        printf("TEMPO=%f\n",TIMER_ELAPSED);

 	printf("\n");
}

/*
  Exercicio (Aula 11)
  
  tarefa1: X = A x B
  tarefa2: Y = C x D
  tarefa3: Z = X + Y
*/

#include <stdio.h>
#include <stdlib.h>

double A[1000][1000],B[1000][1000],C[1000][1000],D[1000][1000],X[1000][1000],Y[1000][1000],Z[1000][1000];

void tarefa1() 
{   
  int i, j, k;

  printf("Tarefa 1\n");
  
  for(i = 0; i < 1000; i++)
    for(j = 0; j < 1000; j++){
      A[i][j] = 2*i + j;
      B[i][j] = i + j;
      X[i][j] = 0;
    }
   
  for(i = 0; i < 1000; i++) 
    for(k = 0; k < 1000; k++) 
      for(j = 0; j < 1000; j++) 
        X[i][j] = X[i][j] + A[i][k]*B[k][j];

  printf("Tarefa 1  FIM\n");
  fflush(stdout);    
}

void tarefa2() 
{   
  int i, j, k;

  printf("Tarefa 2\n");
    
  for(i = 0; i < 1000; i++)
    for(j = 0; j < 1000; j++){
      C[i][j] = i + j;
      D[i][j] = i + 2*j;
      Y[i][j] = 0;
    }

  for(i = 0; i < 1000; i++)
    for(k = 0; k < 1000; k++)
      for(j = 0; j < 1000; j++)
        Y[i][j] = Y[i][j] + C[i][k]*D[k][j];
    
  printf("Tarefa 2  FIM\n");
  fflush(stdout);
}

void tarefa3() 
{ 
  int i,j,k;

  printf("Tarefa 3\n");
    
  for(i = 0; i < 1000; i++)
    for(j = 0; j < 1000; j++) 
      Z[i][j] = 0;
     
  for(i = 0; i < 1000; i++) 
    for(j = 0; j < 1000; j++) 
      Z[i][j] = X[i][j] + Y[i][j];
       
  printf("Z[0][0]=%f Z[300][400]=%f  Z[999][999]=%f\n",Z[0][0], Z[300][400],Z[999][999]);
  fflush(stdout);
  printf("FIM\n");
  fflush(stdout);
}

int main(int argc, char *argv[])
{ 
  tarefa1();
  tarefa2();
  tarefa3();
  return 0;
}
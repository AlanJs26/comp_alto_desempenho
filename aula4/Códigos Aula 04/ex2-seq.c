#include <stdio.h>
int A[2000][2000];
int B[2000][2000];
int C[2000][2000];
int X[2000];
void tar1()
{int i,j;
   for (j=0;j<2000;j++)
      A[0][j]=X[j]; 
   for (i=1;i<2000;i++){
      A[i][0]=A[i-1][0]%1000+X[i] * 5;
      for(j=1;j<2000;j++)
         A[i][j]=A[i][j-1]%100+A[i-1][j-1];
   }
printf("FIM tar1\n");
fflush(stdout);
}
void tar2()
{  int i,j;
   for (j=0;j<2000;j++)
      B[0][j]=j+3;
   for (i=1;i<2000;i++){
      B[i][0]=B[i-1][0]%1000+A[i-1][0]*3;
      for(j=1;j<2000;j++)
         B[i][j]=B[i][j-1]%100+B[i-1][j-1];
   }
printf("FIM tar2\n");
fflush(stdout);
}
void tar3()
{ int i,j;
   for (j=0;j<2000;j++)
      C[0][j]=j+1;
   for (i=1;i<2000;i++){
      C[i][0]=C[i-1][0]%1000+A[i-1][0] * 2;
      for(j=1;j<2000;j++)
         C[i][j]=C[i][j-1]%100+C[i-1][j-1]+2;
   }
printf("FIM tar3\n");
fflush(stdout);
}

void main()
{int i,j;
   for (i=0;i<2000;i++)
      X[i]=i+2;
   tar1();
   tar2();
   tar3();
   printf("A[0][0]=%d A[0][1999]=%d A[1][0]=%d A[500][0]=%d A[1999][1999]=%d \n",A[0][0],A[0][1999],A[1][0],A[500][0],A[1999][1999]);  
   printf("B[0][0]=%d B[0][1999]=%d B[1][0]=%d B[500][0]=%d B[1999][1999]=%d \n",B[0][0],B[0][1999],B[1][0],B[500][0],B[1999][1999]);  
   printf("C[0][0]=%d C[0][1999]=%d C[1][0]=%d C[500][0]=%d C[1999][1999]=%d \n",C[0][0],C[0][1999],C[1][0],C[500][0],C[1999][1999]);
}      
  
    

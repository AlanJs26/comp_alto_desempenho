/* --- Arquivo : exercicio2.c --- */

/* --- inicializacao () --- */
#include <stdlib.h>
#include <pthread.h>
#include <semaphore.h>
typedef struct {pthread_mutex_t sem; int ativado;} Event;
#define Semaph sem_t
#include "type_exercicio2.h"  /* typedef's */
#include "vgp_exercicio2.h"   /* global privada*/
#include "vsl_exercicio2.h"   /* shared local  */
#include "partask_exercicio2.h"
#define _MAX_THREADS_ 100
void insert_id_thread();
int get_id_thread_gl();
char _barrier(int id_task,int id_thread,int numthreads);
void end_barrier (int id_task,int id_thread,int numthreads);
void rm_thread_conflict();
void initial_main(int _cpar_num_tasks_);
void init_create_task(int id_task,int n_threads);
int wait_all();
int wait_proc(int id_task);
int lock(sem_t *sem);
int unlock(sem_t *sem);
int create_sem(sem_t *sem,int valor);
int create_ev(Event *ev);
int rem_ev(Event *ev);
int wait_ev(Event *ev);
int set_ev(Event *ev);
void res_ev(Event *ev);
int read_ev(Event *ev);
int get_mi_id(int mi_id);
#define get_mi_id() get_mi_id(_cpar_id_thread_)
pthread_t **_cpar_tid_;
int *_cpar_task_nthreads_;
extern int *_cpar_sec_parbegin_ ;
extern int *_cpar_count_bar_ ;
extern int *_cpar_count_end_bar_ ;
extern int *_cpar_end_barrier_;
int _cpar_id_task_;
extern int _cpar_num_tasks_;

extern int *_cpar_task_wait_flag_;

extern pthread_mutex_t *_cpar_create_task_flag_;

extern pthread_mutex_t _cpar_mutex_create_thread_ ;

extern pthread_mutex_t *_cpar_mutex_task_flag_ ;

extern pthread_mutex_t *_cpar_mutex_parbegin_ ;

extern pthread_mutex_t *_cpar_mutex_ ;

extern pthread_mutex_t *_cpar_mutex2_ ;

extern pthread_mutex_t *_cpar_mutex3_ ;

extern pthread_mutex_t *_cpar_mutex_bar_ ;

gl_priv *glbpriv;

extern int id_thread_global_next;

typedef struct {unsigned long int tid;int id_thread;struct type_next_id_thread *next;} type_next_id_thread;

typedef struct {unsigned long int tid;int id_thread;type_next_id_thread *next_id_thread;}type_list_id_thread;

extern type_list_id_thread list_thread[1000];

#include "cob_exercicio2.h"
#include <stdio.h>
#include <stdlib.h>
#include "mede_time.h"
   int A[2000][2000];

   int B[2000][2000];

   int C[2000][2000];

   int X[2000];

   Event ev[2000];

void *tar1 (void * arg);   /* --- spec () */
/* -- rs400() : definicao de task  */
void *tar1 (void * arg) 
{  
 int i, j;

   _cpar_arg_task_0_ *_cpar_arg_t_;
   _cpar_arg_t_= (_cpar_arg_task_0_ *)arg;
   int _cpar_id_thread_;
   int _cpar_numthreads_;
   int _cpar_id_task_;
   _cpar_id_task_=0;
   _cpar_id_thread_=_cpar_arg_t_->id_thread;
   _cpar_numthreads_=_cpar_arg_t_->numthreads;
   int _id_thread_;
   insert_id_thread();
   _id_thread_=get_id_thread_gl();

   if (_barrier(_cpar_id_task_,_cpar_id_thread_,_cpar_numthreads_))
   {
   for (j = 0; j < 2000; j++)
        A[0][j] = X[j];
    set_ev(&ev[0]);

    for (i = 1; i < 2000; i++) {
        A[i][0] = A[i - 1][0] % 1000 + X[i] * 5;
        for (j = 1; j < 2000; j++)
            A[i][j] = A[i][j - 1] % 100 + A[i - 1][j - 1];
        set_ev(&ev[i]);
    }
    printf("FIM tar1\n");
    fflush(stdout);

   }
   end_barrier(_cpar_id_task_,_cpar_id_thread_,_cpar_numthreads_);
   rm_thread_conflict();
}

void *tar2 (void * arg);   /* --- spec () */
/* -- rs400() : definicao de task  */
void *tar2 (void * arg) 
{  
 int i, j;

   _cpar_arg_task_1_ *_cpar_arg_t_;
   _cpar_arg_t_= (_cpar_arg_task_1_ *)arg;
   int _cpar_id_thread_;
   int _cpar_numthreads_;
   int _cpar_id_task_;
   _cpar_id_task_=1;
   _cpar_id_thread_=_cpar_arg_t_->id_thread;
   _cpar_numthreads_=_cpar_arg_t_->numthreads;
   int _id_thread_;
   insert_id_thread();
   _id_thread_=get_id_thread_gl();

   if (_barrier(_cpar_id_task_,_cpar_id_thread_,_cpar_numthreads_))
   {
   for (j = 0; j < 2000; j++)
        B[0][j] = j + 3;

    for (i = 1; i < 2000; i++) {
        wait_ev(&ev[i - 1]);
        B[i][0] = B[i - 1][0] % 1000 + A[i - 1][0] * 3;
        for (j = 1; j < 2000; j++)
            B[i][j] = B[i][j - 1] % 100 + B[i - 1][j - 1];
    }
    printf("FIM tar2\n");
    fflush(stdout);

   }
   end_barrier(_cpar_id_task_,_cpar_id_thread_,_cpar_numthreads_);
   rm_thread_conflict();
}

void *tar3 (void * arg);   /* --- spec () */
/* -- rs400() : definicao de task  */
void *tar3 (void * arg) 
{  
 int i, j;

   _cpar_arg_task_2_ *_cpar_arg_t_;
   _cpar_arg_t_= (_cpar_arg_task_2_ *)arg;
   int _cpar_id_thread_;
   int _cpar_numthreads_;
   int _cpar_id_task_;
   _cpar_id_task_=2;
   _cpar_id_thread_=_cpar_arg_t_->id_thread;
   _cpar_numthreads_=_cpar_arg_t_->numthreads;
   int _id_thread_;
   insert_id_thread();
   _id_thread_=get_id_thread_gl();

   if (_barrier(_cpar_id_task_,_cpar_id_thread_,_cpar_numthreads_))
   {
   for (j = 0; j < 2000; j++)
        C[0][j] = j + 1;

    for (i = 1; i < 2000; i++) {
        wait_ev(&ev[i - 1]);
        C[i][0] = C[i - 1][0] % 1000 + A[i - 1][0] * 2;
        for (j = 1; j < 2000; j++)
            C[i][j] = C[i][j - 1] % 100 + C[i - 1][j - 1] + 2;
    }
    printf("FIM tar3\n");
    fflush(stdout);

   }
   end_barrier(_cpar_id_task_,_cpar_id_thread_,_cpar_numthreads_);
   rm_thread_conflict();
}

main()
{
int i;


int _id_thread_,_i_;

int _cpar_id_thread_;
for (_i_=0;_i_<1000;_i_++)

   list_thread[_i_].id_thread = -1;

insert_id_thread();

_id_thread_=get_id_thread_gl();

  _cpar_arg_task_0_ *_cpar_arg_0_;

  _cpar_arg_task_1_ *_cpar_arg_1_;

  _cpar_arg_task_2_ *_cpar_arg_2_;

  _cpar_num_tasks_=3;

  glbpriv=calloc(_MAX_THREADS_,sizeof(gl_priv));

  initial_main(_cpar_num_tasks_);


   for (i = 0; i < 2000; i++) {
        X[i] = i + 2;
        create_ev(&ev[i]);
    }

    TIMER_CLEAR;
    TIMER_START;

    
pthread_t  _cpar_tid_1;

pthread_mutex_lock(&_cpar_mutex_create_thread_);
pthread_create(&_cpar_tid_1,NULL,ROT1,(void *) NULL);

pthread_mutex_unlock(&_cpar_mutex_create_thread_);

pthread_join(_cpar_tid_1,NULL);


    TIMER_STOP;

    for (i = 0; i < 2000; i++) {
        rem_ev(&ev[i]);
    }

    printf("A[0][0]=%d A[0][1999]=%d A[1][0]=%d A[500][0]=%d A[1999][1999]=%d \n",
           A[0][0], A[0][1999], A[1][0], A[500][0], A[1999][1999]);
    printf("B[0][0]=%d B[0][1999]=%d B[1][0]=%d B[500][0]=%d B[1999][1999]=%d \n",
           B[0][0], B[0][1999], B[1][0], B[500][0], B[1999][1999]);
    printf("C[0][0]=%d C[0][1999]=%d C[1][0]=%d C[500][0]=%d C[1999][1999]=%d \n",
           C[0][0], C[0][1999], C[1][0], C[500][0], C[1999][1999]);
    printf("TEMPO PIPELINE: %12.7f s\n", TIMER_ELAPSED);
    fflush(stdout);
    return 0;
   wait_all();      /* --- rs307()  */
}

#include "cob_exercicio2"

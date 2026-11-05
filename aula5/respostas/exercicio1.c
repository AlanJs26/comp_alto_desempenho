/* --- Arquivo : exercicio1.c --- */

/* --- inicializacao () --- */
#include <stdlib.h>
#include <pthread.h>
#include <semaphore.h>
typedef struct {pthread_mutex_t sem; int ativado;} Event;
#define Semaph sem_t
#include "type_exercicio1.h"  /* typedef's */
#include "vgp_exercicio1.h"   /* global privada*/
#include "vsl_exercicio1.h"   /* shared local  */
#include "partask_exercicio1.h"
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

#include "cob_exercicio1.h"
#include <stdio.h>
   Semaph fork[5];

   int x[5];

   int y[5];

void thinking(i)
int i;
{
int a[1000];

int b[1000];


int _id_thread_=get_id_thread_gl();

   for(glbpriv[_id_thread_].p = 0; glbpriv[_id_thread_].p < 1000; glbpriv[_id_thread_].p++)
        a[glbpriv[_id_thread_].p] = glbpriv[_id_thread_].p;

    b[0] = 10; 

    for(glbpriv[_id_thread_].p = 1; glbpriv[_id_thread_].p < 1000; glbpriv[_id_thread_].p++){  /* simulando thinking */
        a[glbpriv[_id_thread_].p]=(a[glbpriv[_id_thread_].p]+b[glbpriv[_id_thread_].p-1]+glbpriv[_id_thread_].p)%14;
        b[glbpriv[_id_thread_].p]=2*a[glbpriv[_id_thread_].p]+7;
    }
    x[i]=b[99];
}

void eating(i)
int i;
{
int a[1000];

int b[1000];


int _id_thread_=get_id_thread_gl();

   printf("Philosopher %d eating\n",i);
    fflush(stdout);
    for(glbpriv[_id_thread_].p = 0; glbpriv[_id_thread_].p < 100; glbpriv[_id_thread_].p++)
        a[glbpriv[_id_thread_].p] = glbpriv[_id_thread_].p;
   
    b[0] = 10;

    for(glbpriv[_id_thread_].p = 1; glbpriv[_id_thread_].p < 100; glbpriv[_id_thread_].p++){  /* simulando eating */
        a[glbpriv[_id_thread_].p]=(a[glbpriv[_id_thread_].p]+b[glbpriv[_id_thread_].p-1]+glbpriv[_id_thread_].p)%15;
        b[glbpriv[_id_thread_].p]=2*a[glbpriv[_id_thread_].p]+7;
    }
    y[i]=b[9];
}

void Philosopher(i)
int i;
{
int k;


int _id_thread_=get_id_thread_gl();

   for(k = 0; k < 1000; k++) {  
        thinking(i);
        if (i == 4) {
            lock(&fork[0]);
            lock(&fork[4]);
        } else {
            lock(&fork[i]);
            lock(&fork[i + 1]);
        }
        eating(i);
        if (i == 4) {
            unlock(&fork[0]);
            unlock(&fork[4]);
        } else {
            unlock(&fork[i]);
            unlock(&fork[i + 1]);
        }
    }
}

void *dinner (void * arg);   /* --- spec () */
/* -- rs400() : definicao de task  */
void *dinner (void * arg) 
{  
 int i;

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
               };

      end_barrier(_cpar_id_task_,_cpar_id_thread_,_cpar_numthreads_);

{
   int i_, n_;
   n_ = (4 - 0 + 1) / _cpar_numthreads_;
   if (((4 - 0 + 1) % _cpar_numthreads_) != 0)
      n_++;
   i_ = 0 + _cpar_id_thread_ * n_;

   for (i = i_; ((i < (i_ + n_)) && (i <= 4)); i++) {
        Philosopher(i); 
    }
}
     if (_barrier(_cpar_id_task_,_cpar_id_thread_,_cpar_numthreads_))  /* --- forall () */
  {


   }
   end_barrier(_cpar_id_task_,_cpar_id_thread_,_cpar_numthreads_);
   rm_thread_conflict();
}

main()
{

int _id_thread_,_i_;

int _cpar_id_thread_;
for (_i_=0;_i_<1000;_i_++)

   list_thread[_i_].id_thread = -1;

insert_id_thread();

_id_thread_=get_id_thread_gl();

  _cpar_arg_task_0_ *_cpar_arg_0_;

  _cpar_num_tasks_=1;

  glbpriv=calloc(_MAX_THREADS_,sizeof(gl_priv));

  initial_main(_cpar_num_tasks_);


   create_sem(&fork[0],1);
    create_sem(&fork[1],1);
    create_sem(&fork[2],1);
    create_sem(&fork[3],1);
    create_sem(&fork[4],1);
      
   init_create_task(0,5);

   sh_0=(shared_local_0 *) calloc(1,sizeof(shared_local_0));

   _cpar_arg_0_=(_cpar_arg_task_0_ *) calloc(5,sizeof(_cpar_arg_task_0_ ));

   for(_cpar_id_thread_=0;_cpar_id_thread_<5;_cpar_id_thread_++) {

      _cpar_arg_0_[_cpar_id_thread_].id_thread=_cpar_id_thread_;

      _cpar_arg_0_[_cpar_id_thread_].numthreads=5;

      pthread_mutex_lock(&_cpar_mutex_create_thread_);

      if (pthread_create(&_cpar_tid_[0][_cpar_id_thread_],NULL,dinner,(void *)&_cpar_arg_0_[_cpar_id_thread_])){

        fprintf(stderr,"Cannot create thread ");

      pthread_mutex_unlock(&_cpar_mutex_create_thread_);

        exit(1);

    } 

      pthread_mutex_unlock(&_cpar_mutex_create_thread_);

 }  

      pthread_mutex_unlock(&_cpar_create_task_flag_[0]);

      _cpar_task_wait_flag_[0]=0;

    wait_all();
    rem_sem(&fork[0]);
    rem_sem(&fork[1]);
    rem_sem(&fork[2]);
    rem_sem(&fork[3]);
    rem_sem(&fork[4]);
    printf("x[0]=%d x[1]=%d x[2]=%d x[3]=%d x[4]=%d\n",x[0],x[1],x[2],x[3],x[4]);
    printf("y[0]=%d y[1]=%d y[2]=%d y[3]=%d y[4]=%d\n",y[0],y[1],y[2],y[3],y[4]);
    fflush(stdout);
    return 0;
   wait_all();      /* --- rs307()  */
}

#include "cob_exercicio1"

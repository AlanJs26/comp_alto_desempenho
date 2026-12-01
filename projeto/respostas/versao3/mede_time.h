#ifndef MEDE_TIME_H
#define MEDE_TIME_H
#include <sys/time.h>

static struct timeval _t1, _t2;
#define TIMER_CLEAR
#define TIMER_START gettimeofday(&_t1, NULL)
#define TIMER_STOP gettimeofday(&_t2, NULL)
#define TIMER_ELAPSED ((_t2.tv_sec - _t1.tv_sec) + (_t2.tv_usec - _t1.tv_usec)/1000000.0)

#endif

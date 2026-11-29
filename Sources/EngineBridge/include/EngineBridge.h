#pragma once
#ifdef __cplusplus
extern "C" {
#endif
void * calc_create(void);
void calc_destroy(void *);
void calc_send(void *, int command);
void calc_mode(void *, int mode);
const char * calc_display(void *);
const char * calc_expression(void *);
int calc_error(void *);
const char * calc_radix(void *, unsigned radix);
unsigned calc_history_revision(void *);
unsigned calc_history_count(void *);
const char * calc_history_expression(void *, unsigned index);
const char * calc_history_result(void *, unsigned index);
unsigned calc_memory_count(void *);
const char *calc_memory_value(void *, unsigned index);
void calc_memory_action(void *, int action, unsigned index);
void calc_history_clear(void *);
const char *calc_history_commands(void *, unsigned index);
const char *calc_state_commands(void *);
int calc_replay(void *, const int *commands, unsigned count, int mode, int angle);
int calc_input_empty(void *);
unsigned calc_event_revision(void *);
int calc_event_code(void *);
const char *calc_memory_export(void *);
int calc_memory_import(void *, const char *);
#ifdef __cplusplus
}
#endif

#pragma once
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>

typedef struct OtterRuntime OtterRuntime;
typedef struct OrtRunOptions OrtRunOptions;

// All buffers are borrowed for the duration of the call. The caller serializes access.
OtterRuntime *otter_open(const void *model, size_t length, char *error, size_t capacity);
void otter_close(OtterRuntime *runtime);

// A new cancellation token per prediction; cancel is safe from another thread.
OrtRunOptions *otter_new_run(void);
void otter_cancel(OrtRunOptions *run);
void otter_free_run(OrtRunOptions *run);

// Half-precision buffers contain IEEE 754 binary16 bit patterns. No data is retained.
bool otter_run(OtterRuntime *runtime, OrtRunOptions *run, uint16_t board[1152], int64_t history[20],
               uint8_t mask[20], int64_t active, int64_t opponent, int64_t time_control,
               uint16_t clock[2], uint16_t policy[4208], char *error, size_t capacity);

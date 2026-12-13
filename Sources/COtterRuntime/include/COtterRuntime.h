#pragma once
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>

typedef struct OtterRuntime OtterRuntime;

// All buffers are borrowed for the duration of the call. The caller serializes access.
OtterRuntime *otter_open(const void *model, size_t length, char *error, size_t capacity);
void otter_close(OtterRuntime *runtime);

// Half-precision buffers contain IEEE 754 binary16 bit patterns. No data is retained.
bool otter_run(OtterRuntime *runtime, uint16_t board[1152], int64_t history[20],
               uint8_t mask[20], int64_t active, int64_t opponent, int64_t time_control,
               uint16_t clock[2], uint16_t policy[4208], char *error, size_t capacity);

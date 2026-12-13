#include "COtterRuntime.h"
#include <onnxruntime/onnxruntime_c_api.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>

struct OtterRuntime {
    const OrtApi *api;
    OrtEnv *env;
    OrtSession *session;
    OrtMemoryInfo *memory;
};

// Report the first error and unwind any partially created native resources.
#define CHECK(call) do { \
    OrtStatus *failure = api->call; \
    if (failure != NULL) { \
        snprintf(error, capacity, "%s", api->GetErrorMessage(failure)); \
        api->ReleaseStatus(failure); \
        goto cleanup; \
    } \
} while (0)

void otter_close(OtterRuntime *runtime) {
    if (!runtime) return;
    const OrtApi *api = runtime->api;
    if (runtime->session) api->ReleaseSession(runtime->session);
    if (runtime->memory) api->ReleaseMemoryInfo(runtime->memory);
    if (runtime->env) api->ReleaseEnv(runtime->env);
    free(runtime);
}

OtterRuntime *otter_open(const void *model, size_t length, char *error, size_t capacity) {
    const OrtApi *api = OrtGetApiBase()->GetApi(ORT_API_VERSION);
    if (!api) {
        snprintf(error, capacity, "Incompatible ONNX Runtime API");
        return NULL;
    }
    OtterRuntime *runtime = calloc(1, sizeof(*runtime));
    if (!runtime) {
        snprintf(error, capacity, "Could not allocate the Otter session");
        return NULL;
    }
    runtime->api = api;
    OrtSessionOptions *options = NULL;
    bool ready = false;
    CHECK(CreateEnv(ORT_LOGGING_LEVEL_WARNING, "OtterEmbedded", &runtime->env));
    CHECK(CreateSessionOptions(&options));
    // Extended graph fusion in ORT 1.24.2 fails on the pinned FP16 layer norm.
    CHECK(SetSessionGraphOptimizationLevel(options, ORT_ENABLE_BASIC));
    CHECK(SetIntraOpNumThreads(options, 2));
    CHECK(AddSessionConfigEntry(options, "session.intra_op.allow_spinning", "0"));
    // Avoid retaining a large inference arena between occasional chess moves.
    CHECK(DisableCpuMemArena(options));
    CHECK(CreateCpuMemoryInfo(OrtArenaAllocator, OrtMemTypeDefault, &runtime->memory));
    CHECK(CreateSessionFromArray(runtime->env, model, length, options, &runtime->session));
    ready = true;

cleanup:
    if (options) api->ReleaseSessionOptions(options);
    if (ready) return runtime;
    otter_close(runtime);
    return NULL;
}

OrtRunOptions *otter_new_run(void) {
    const OrtApi *api = OrtGetApiBase()->GetApi(ORT_API_VERSION);
    if (!api) return NULL;
    OrtRunOptions *run = NULL;
    OrtStatus *failure = api->CreateRunOptions(&run);
    if (failure) {
        api->ReleaseStatus(failure);
        return NULL;
    }
    return run;
}

void otter_cancel(OrtRunOptions *run) {
    const OrtApi *api = OrtGetApiBase()->GetApi(ORT_API_VERSION);
    OrtStatus *failure = api->RunOptionsSetTerminate(run);
    if (failure) api->ReleaseStatus(failure);
}

void otter_free_run(OrtRunOptions *run) {
    OrtGetApiBase()->GetApi(ORT_API_VERSION)->ReleaseRunOptions(run);
}

static bool predict(OtterRuntime *runtime, OrtRunOptions *run, uint16_t board[1152], int64_t history[20],
                    uint8_t mask[20], int64_t active, int64_t opponent, int64_t time_control,
                    uint16_t clock[2], uint16_t policy[4208], char *error, size_t capacity) {
    // The model is SHA-256 pinned before loading. Supplying an output tensor
    // lets ORT validate both its shape and its type before writing our buffer.
    const OrtApi *api = runtime->api;
    const char *names[] = {
        "board", "history_ids", "history_mask", "active_elo", "opponent_elo", "tc", "clock"
    };
    const char *result = "policy_logits";
    const int64_t boardShape[] = {1, 18, 8, 8};
    const int64_t historyShape[] = {1, 20};
    const int64_t scalarShape[] = {1};
    const int64_t clockShape[] = {1, 2};
    const int64_t policyShape[] = {1, 4208};
    OrtValue *inputs[7] = {0};
    OrtValue *output = NULL;
    bool success = false;

#define TENSOR(target, data, count, shape, type) \
    CHECK(CreateTensorWithDataAsOrtValue(runtime->memory, data, (count) * sizeof(*(data)), \
          shape, sizeof(shape) / sizeof(int64_t), ONNX_TENSOR_ELEMENT_DATA_TYPE_##type, &(target)))
    TENSOR(inputs[0], board, 1152, boardShape, FLOAT16);
    TENSOR(inputs[1], history, 20, historyShape, INT64);
    TENSOR(inputs[2], mask, 20, historyShape, BOOL);
    TENSOR(inputs[3], &active, 1, scalarShape, INT64);
    TENSOR(inputs[4], &opponent, 1, scalarShape, INT64);
    TENSOR(inputs[5], &time_control, 1, scalarShape, INT64);
    TENSOR(inputs[6], clock, 2, clockShape, FLOAT16);
    TENSOR(output, policy, 4208, policyShape, FLOAT16);
#undef TENSOR

    CHECK(Run(runtime->session, run, names, (const OrtValue *const *)inputs,
              7, &result, 1, &output));
    success = true;

cleanup:
    for (size_t i = 0; i < 7; ++i) {
        if (inputs[i]) api->ReleaseValue(inputs[i]);
    }
    if (output) api->ReleaseValue(output);
    return success;
}

typedef struct {
    OtterRuntime *runtime;
    OrtRunOptions *run;
    uint16_t *board;
    int64_t *history;
    uint8_t *mask;
    int64_t active, opponent, time_control;
    uint16_t *clock, *policy;
    char *error;
    size_t capacity;
    bool success;
} Prediction;

static void *run_prediction(void *context) {
    Prediction *p = context;
    p->success = predict(p->runtime, p->run, p->board, p->history, p->mask, p->active, p->opponent,
                         p->time_control, p->clock, p->policy, p->error, p->capacity);
    return NULL;
}

bool otter_run(OtterRuntime *runtime, OrtRunOptions *run, uint16_t board[1152], int64_t history[20],
               uint8_t mask[20], int64_t active, int64_t opponent, int64_t time_control,
               uint16_t clock[2], uint16_t policy[4208], char *error, size_t capacity) {
    // The Arm KleidiAI kernel in 1.24.2 caches pointer tables for every
    // distinct input until the calling thread exits, even across sessions.
    Prediction p = { runtime, run, board, history, mask, active, opponent, time_control,
                     clock, policy, error, capacity, false };
    pthread_t worker;
    if (pthread_create(&worker, NULL, run_prediction, &p) != 0) {
        snprintf(error, capacity, "Could not start the inference thread");
        return false;
    }
    pthread_join(worker, NULL);
    return p.success;
}

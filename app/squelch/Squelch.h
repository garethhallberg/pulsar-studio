#include <stdbool.h>
#include <stdint.h>

// One app window and one engine. The offline host is for the smoke test.
bool sq_open(bool offline);
void sq_close(void);
bool sq_play(bool running);
bool sq_control(uint32_t control, double value);
bool sq_bank(uint32_t bank);
bool sq_length(uint32_t bank, uint32_t length);
bool sq_step(uint32_t bank, uint32_t index, uint32_t note, int32_t octave,
             bool accent, bool slide, bool gate);
bool sq_audition(uint32_t note, int32_t octave, bool accent);
int64_t sq_position(void);
double sq_test_rms(uint32_t frames);

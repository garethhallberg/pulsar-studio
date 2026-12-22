#include <stddef.h>
#include <stdbool.h>
#include <stdint.h>

// All windows share one engine. A non-zero rate selects the device-free test host.
bool studio_open(uint32_t test_rate);
void studio_close(void);
bool studio_play(bool running);
bool studio_control(uint32_t control, double value);
bool sq_bank(uint32_t bank);
bool sq_length(uint32_t bank, uint32_t length);
bool sq_step(uint32_t bank, uint32_t index, uint32_t note, int32_t octave,
             bool accent, bool slide, bool gate);
bool sq_audition(uint32_t note, int32_t octave, bool accent);
int64_t studio_position(void);
double studio_test_rms(uint32_t frames);

uint32_t studio_rate(void);
bool drum_voice(uint32_t row, double level, double tune, double decay);
bool drum_hit(uint32_t row, bool accent);
bool drum_step(uint32_t bank, uint32_t row, uint32_t index, bool on);
bool drum_bank(uint32_t bank);
bool drum_length(uint32_t bank, uint32_t length);

bool rack_wire(uint32_t input, uint32_t source);
bool rack_knob(uint32_t index, double value);
bool rack_setting(uint32_t id, double value);
bool rack_sample(uint32_t slot, const int16_t *pcm, size_t frames);
float rack_trace(uint32_t index);
bool rack_bank(uint32_t bank);

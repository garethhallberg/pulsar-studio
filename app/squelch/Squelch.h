#include <stddef.h>
#include <stdbool.h>
#include <stdint.h>

// All windows share one engine. A non-zero rate selects the device-free test host.
bool studio_open(uint32_t test_rate);
void studio_close(void);
float mixer_meter(uint32_t index);
bool mixer_control(uint32_t channel, uint32_t id, double value);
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
bool drum_voice(bool vector, uint32_t row, double level, double tune, double decay);
bool drum_hit(bool vector, uint32_t row, bool accent);
bool drum_step(bool vector, uint32_t bank, uint32_t row, uint32_t index, bool on);
bool drum_bank(bool vector, uint32_t bank);
bool drum_length(bool vector, uint32_t bank, uint32_t length);

bool rack_wire(uint32_t input, uint32_t source);
bool rack_knob(uint32_t index, double value);
bool rack_setting(uint32_t id, double value);
bool rack_sample(uint32_t slot, const int16_t *pcm, size_t frames);
float rack_trace(uint32_t index);
bool rack_bank(uint32_t bank);

bool studio_section(uint32_t index, uint32_t bars, double tempo, uint32_t banks,
                    uint32_t fills, uint32_t mutes, uint32_t effects);
bool studio_entry(uint32_t index, uint32_t section);
bool studio_order_length(uint32_t length);
bool studio_mode(uint32_t mode);
bool studio_cue(uint32_t index);

bool nova_control(uint32_t id, double value);
bool nova_bank(uint32_t bank);
bool nova_length(uint32_t bank, uint32_t length);
bool nova_step(uint32_t bank, uint32_t step, int32_t count, uint64_t notes);
bool nova_note(uint32_t note, bool on);

bool orbit_control(uint32_t id, double value);
bool orbit_bank(uint32_t bank);
bool orbit_length(uint32_t bank, uint32_t length);
bool orbit_step(uint32_t bank, uint32_t step, uint32_t note, int32_t octave,
                bool accent, bool tie, bool gate);
bool orbit_key(uint32_t note, bool on);

// Pair begin and finish on the same thread, then render on a worker.
bool wav_begin(void);
bool wav_finish(bool valid);
void wav_cancel(void);
double wav_progress(void);
typedef struct { double seconds, tail, peak, true_peak, lufs; } WavSummary;
typedef enum { WavComplete, WavCancelled, WavTooLong, WavWriteFailed, WavInvalid } WavResult;
WavResult wav_render(const char *path, uint32_t rate, uint16_t bits, uint32_t bars,
                     bool tail, double target, WavSummary *out);

// kind is the stable index in pulsar_engine::calls::NAMES.
typedef struct { double at; uint32_t kind; double args[5]; } TakeRow;
void take_begin(void);
size_t take_count(void);
bool take_read(TakeRow *rows, size_t count, bool begin_events);
bool take_valid(TakeRow row, bool initial);
double take_position(void);
// The step a control goes back to the take: 0 if you haven't moved it, infinity until Stop.
double take_hand(uint32_t kind, double a, double b);
// The moves start again every `period` steps. 0 plays them once.
bool take_play(const TakeRow *opening, size_t n, const TakeRow *events, size_t count, bool exporting, int32_t entry,
               double period);

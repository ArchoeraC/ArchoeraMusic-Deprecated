#ifndef AUDIO_PROCESSOR_H
#define AUDIO_PROCESSOR_H

#include <vector>
#include <string>

namespace arch {

struct EqualizerBand {
    float frequency;
    float gain;
    float q;
};

class AudioProcessor {
public:
    virtual ~AudioProcessor() = default;
    
    virtual bool initialize(int sampleRate, int channels) = 0;
    virtual void process(float* left, float* right, int numSamples) = 0;
    
    virtual bool setEqualizer(const std::vector<EqualizerBand>& bands) = 0;
    virtual bool setReverb(float amount) = 0;
    virtual bool setBassBoost(float amount) = 0;
    
    static AudioProcessor* create();
};

} // namespace arch

#endif // AUDIO_PROCESSOR_H

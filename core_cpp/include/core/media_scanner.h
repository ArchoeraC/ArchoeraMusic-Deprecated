#ifndef MEDIA_SCANNER_H
#define MEDIA_SCANNER_H

#include <cstdint>
#include <string>
#include <vector>
#include <functional>

namespace arch {

struct MediaInfo {
    std::string path;
    std::string title;
    std::string artist;
    std::string album;
    std::string albumArtist;
    int trackNumber;
    int year;
    std::string genre;
    int64_t duration;
    std::string coverArtPath;
};

class MediaScanner {
public:
    using ScanCallback = std::function<void(const MediaInfo&)>;
    using ProgressCallback = std::function<void(int current, int total)>;
    
    virtual ~MediaScanner() = default;
    
    virtual bool scanDirectory(const std::string& path, ScanCallback callback) = 0;
    virtual bool scanFile(const std::string& path, MediaInfo& info) = 0;
    virtual void cancel() = 0;
    
    virtual bool isScanning() const = 0;
    virtual int getScannedCount() const = 0;
    
    static MediaScanner* create();
};

} // namespace arch

#endif // MEDIA_SCANNER_H

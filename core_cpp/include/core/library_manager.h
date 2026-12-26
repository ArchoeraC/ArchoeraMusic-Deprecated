#ifndef LIBRARY_MANAGER_H
#define LIBRARY_MANAGER_H

#include "media_scanner.h"
#include <string>
#include <vector>
#include <map>

namespace arch {

class LibraryManager {
public:
    virtual ~LibraryManager() = default;
    
    virtual bool initialize(const std::string& libraryPath) = 0;
    virtual void shutdown() = 0;
    
    virtual bool addMedia(const MediaInfo& info) = 0;
    virtual bool removeMedia(const std::string& path) = 0;
    virtual bool updateMedia(const MediaInfo& info) = 0;
    
    virtual MediaInfo getMedia(const std::string& path) const = 0;
    virtual std::vector<MediaInfo> getAllMedia() const = 0;
    virtual std::vector<MediaInfo> searchMedia(const std::string& query) const = 0;
    
    virtual std::vector<std::string> getAllArtists() const = 0;
    virtual std::vector<std::string> getAllAlbums() const = 0;
    virtual std::vector<std::string> getAllGenres() const = 0;
    
    virtual int getMediaCount() const = 0;
    
    static LibraryManager* create();
};

} // namespace arch

#endif // LIBRARY_MANAGER_H

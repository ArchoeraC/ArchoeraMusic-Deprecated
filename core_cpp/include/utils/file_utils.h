#ifndef FILE_UTILS_H
#define FILE_UTILS_H

#include <cstdint>
#include <string>
#include <vector>

namespace arch {

class FileUtils {
public:
    static bool exists(const std::string& path);
    static bool isDirectory(const std::string& path);
    static bool isFile(const std::string& path);
    
    static bool createDirectory(const std::string& path);
    static bool deleteFile(const std::string& path);
    static bool deleteDirectory(const std::string& path);
    
    static std::string getFileName(const std::string& path);
    static std::string getDirectory(const std::string& path);
    static std::string getExtension(const std::string& path);
    
    static std::vector<std::string> listFiles(const std::string& directory);
    static std::vector<std::string> listDirectories(const std::string& directory);
    
    static int64_t getFileSize(const std::string& path);
    static int64_t getFileModifiedTime(const std::string& path);
    
    static std::string getHomeDirectory();
    static std::string getDataDirectory();
    static std::string getCacheDirectory();
};

} // namespace arch

#endif // FILE_UTILS_H

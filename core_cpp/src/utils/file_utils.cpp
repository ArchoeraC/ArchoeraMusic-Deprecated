#include "utils/file_utils.h"
#include "utils/logger.h"
#include <filesystem>
#include <algorithm>

namespace arch {

namespace fs = std::filesystem;

bool FileUtils::exists(const std::string& path) {
    return fs::exists(path);
}

bool FileUtils::isDirectory(const std::string& path) {
    return fs::is_directory(path);
}

bool FileUtils::isFile(const std::string& path) {
    return fs::is_regular_file(path);
}

bool FileUtils::createDirectory(const std::string& path) {
    try {
        return fs::create_directories(path);
    } catch (const std::exception& e) {
        LOG_ERROR("Failed to create directory: " + std::string(e.what()));
        return false;
    }
}

bool FileUtils::deleteFile(const std::string& path) {
    try {
        return fs::remove(path);
    } catch (const std::exception& e) {
        LOG_ERROR("Failed to delete file: " + std::string(e.what()));
        return false;
    }
}

bool FileUtils::deleteDirectory(const std::string& path) {
    try {
        return fs::remove_all(path) > 0;
    } catch (const std::exception& e) {
        LOG_ERROR("Failed to delete directory: " + std::string(e.what()));
        return false;
    }
}

std::string FileUtils::getFileName(const std::string& path) {
    return fs::path(path).filename().string();
}

std::string FileUtils::getDirectory(const std::string& path) {
    return fs::path(path).parent_path().string();
}

std::string FileUtils::getExtension(const std::string& path) {
    return fs::path(path).extension().string();
}

std::vector<std::string> FileUtils::listFiles(const std::string& directory) {
    std::vector<std::string> files;
    try {
        for (const auto& entry : fs::directory_iterator(directory)) {
            if (entry.is_regular_file()) {
                files.push_back(entry.path().string());
            }
        }
    } catch (const std::exception& e) {
        LOG_ERROR("Failed to list files: " + std::string(e.what()));
    }
    return files;
}

std::vector<std::string> FileUtils::listDirectories(const std::string& directory) {
    std::vector<std::string> dirs;
    try {
        for (const auto& entry : fs::directory_iterator(directory)) {
            if (entry.is_directory()) {
                dirs.push_back(entry.path().string());
            }
        }
    } catch (const std::exception& e) {
        LOG_ERROR("Failed to list directories: " + std::string(e.what()));
    }
    return dirs;
}

int64_t FileUtils::getFileSize(const std::string& path) {
    try {
        return static_cast<int64_t>(fs::file_size(path));
    } catch (const std::exception& e) {
        LOG_ERROR("Failed to get file size: " + std::string(e.what()));
        return -1;
    }
}

int64_t FileUtils::getFileModifiedTime(const std::string& path) {
    try {
        auto ftime = fs::last_write_time(path);
        auto sctp = std::chrono::time_point_cast<std::chrono::system_clock::duration>(
            ftime - fs::file_time_type::clock::now() + std::chrono::system_clock::now());
        return std::chrono::duration_cast<std::chrono::seconds>(sctp.time_since_epoch()).count();
    } catch (const std::exception& e) {
        LOG_ERROR("Failed to get file modified time: " + std::string(e.what()));
        return -1;
    }
}

std::string FileUtils::getHomeDirectory() {
#ifdef _WIN32
    const char* userprofile = std::getenv("USERPROFILE");
    if (userprofile && *userprofile) {
        return std::string(userprofile);
    }
    // fallback
    const char* homedrive = std::getenv("HOMEDRIVE");
    const char* homepath = std::getenv("HOMEPATH");
    if (homedrive && homepath) {
        return std::string(homedrive) + std::string(homepath);
    }
    return "";
#else
    const char* home = std::getenv("HOME");
    if (home && *home) {
        return std::string(home);
    }
    return "";
#endif
}

std::string FileUtils::getDataDirectory() {
    // Platform-specific implementation
#ifdef _WIN32
    const char* appdata = std::getenv("APPDATA");
    if (appdata && *appdata) {
        return std::string(appdata) + "\\ArchoeraMusic";
    }
    return "";
#else
    return getHomeDirectory() + "/.local/share/ArchoeraMusic";
#endif
}

std::string FileUtils::getCacheDirectory() {
    // Platform-specific implementation
#ifdef _WIN32
    const char* localappdata = std::getenv("LOCALAPPDATA");
    if (localappdata && *localappdata) {
        return std::string(localappdata) + "\\ArchoeraMusic\\Cache";
    }
    return "";
#else
    return getHomeDirectory() + "/.cache/ArchoeraMusic";
#endif
}

} // namespace arch

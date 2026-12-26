#include "utils/logger.h"
#include <fstream>
#include <iostream>
#include <ctime>
#include <mutex>

namespace arch {

Logger& Logger::getInstance() {
    static Logger instance;
    return instance;
}

void Logger::setLogLevel(LogLevel level) {
    m_logLevel = level;
}

void Logger::setLogFile(const std::string& path) {
    m_logFile = path;
}

void Logger::log(LogLevel level, const std::string& message) {
    if (level < m_logLevel) {
        return;
    }
    
    static const char* levelStrings[] = {
        "DEBUG", "INFO", "WARNING", "ERROR"
    };
    
    time_t now = time(nullptr);
    char timestamp[64];
    strftime(timestamp, sizeof(timestamp), "%Y-%m-%d %H:%M:%S", localtime(&now));
    
    std::string logLine = std::string("[") + timestamp + "] [" + 
                          levelStrings[static_cast<int>(level)] + "] " + message;
    
    if (!m_logFile.empty()) {
        std::ofstream file(m_logFile, std::ios::app);
        if (file.is_open()) {
            file << logLine << std::endl;
        }
    } else {
        std::cout << logLine << std::endl;
    }
}

void Logger::debug(const std::string& message) {
    log(LogLevel::Debug, message);
}

void Logger::info(const std::string& message) {
    log(LogLevel::Info, message);
}

void Logger::warning(const std::string& message) {
    log(LogLevel::Warning, message);
}

void Logger::error(const std::string& message) {
    log(LogLevel::Error, message);
}

} // namespace arch

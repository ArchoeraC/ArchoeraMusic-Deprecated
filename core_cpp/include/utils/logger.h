#ifndef LOGGER_H
#define LOGGER_H

#include <string>

namespace arch {

enum class LogLevel {
    Debug,
    Info,
    Warning,
    Error
};

class Logger {
public:
    static Logger& getInstance();
    
    void setLogLevel(LogLevel level);
    void setLogFile(const std::string& path);
    
    void debug(const std::string& message);
    void info(const std::string& message);
    void warning(const std::string& message);
    void error(const std::string& message);
    
    void log(LogLevel level, const std::string& message);
    
private:
    Logger() = default;
    ~Logger() = default;
    Logger(const Logger&) = delete;
    Logger& operator=(const Logger&) = delete;
    
    LogLevel m_logLevel = LogLevel::Info;
    std::string m_logFile;
};

#define LOG_DEBUG(msg) arch::Logger::getInstance().debug(msg)
#define LOG_INFO(msg) arch::Logger::getInstance().info(msg)
#define LOG_WARNING(msg) arch::Logger::getInstance().warning(msg)
#define LOG_ERROR(msg) arch::Logger::getInstance().error(msg)

} // namespace arch

#endif // LOGGER_H

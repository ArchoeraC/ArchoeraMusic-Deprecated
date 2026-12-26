cmake_minimum_required(VERSION 3.15)
project(ArchoeraCore VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

# ================================================================
#                    项目选项配置
# ================================================================
option(BUILD_SHARED_LIBS "Build shared libraries" ON)
option(ENABLE_TESTS "Enable tests" OFF)

# AudioCore: Native audio framework (MP3/FLAC/WAV)
option(USE_AUDIOCORE "Enable AudioCore native decoder (minimp3/dr_flac/dr_wav)" ON)
option(AUDIOCORE_DOWNLOAD_DEPS "Auto-download third-party decoder libs" OFF)

# FFmpeg: Fallback decoder for all other formats
option(USE_FFMPEG "Enable FFmpeg as fallback decoder backend" OFF)
option(FFMPEG_STATIC "Use static FFmpeg linking (GPL-3 required)" OFF)
option(FFMPEG_REQUIRED "Fail if FFmpeg not found" OFF)
option(FFMPEG_FROM_SOURCE "Build FFmpeg from source" OFF)

# FFmpeg paths (for pre-built libraries)
set(FFMPEG_ROOT "" CACHE PATH "FFmpeg installation root directory")
set(FFMPEG_LIBRARY_DIR "" CACHE PATH "FFmpeg library directory")
set(FFMPEG_INCLUDE_DIR "" CACHE PATH "FFmpeg include directory")


# ================================================================
#              AudioCore: 非FFmpeg音频处理框架
# ================================================================
if(USE_AUDIOCORE)
    message(STATUS "============================================")
    message(STATUS "  启用 AudioCore 非FFmpeg音频框架")
    message(STATUS "    支持: MP3 (minimp3), FLAC (dr_flac), WAV (dr_wav)")
    message(STATUS "    输出: WASAPI / CoreAudio / PulseAudio+ALSA")
    message(STATUS "============================================")

    # ---- AudioCore 源文件 (仅在此处定义列表) ----
    set(AUDIOCORE_SOURCES
        src/audio_core.cpp       # 解码器 + DSP效果
        src/audio_pipeline.cpp   # 环形缓冲区 + 流式管线
        src/audio_output.cpp     # 跨平台音频输出
    )

    set(AUDIOCORE_HEADERS
        include/audio_core.h     # 公共接口头文件
    )

    # ---- 自动下载第三方依赖库 ----
    if(AUDIOCORE_DOWNLOAD_DEPS)
        message(STATUS "正在下载第三方音频解码库...")

        set(DEPS_DIR "${CMAKE_CURRENT_SOURCE_DIR}/include/third_party")
        file(MAKE_DIRECTORY ${DEPS_DIR})

        # minimp3 (MP3解码, CC0许可证)
        if(NOT EXISTS "${DEPS_DIR}/minimp3_ex.h")
            message(STATUS "  下载 minimp3_ex.h ...")
            file(DOWNLOAD
                "https://raw.githubusercontent.com/lieff/minimp3/master/minimp3_ex.h"
                "${DEPS_DIR}/minimp3_ex.h"
                STATUS download_status
                SHOW_PROGRESS
            )
            list(GET download_status 0 status_code)
            if(NOT status_code EQUAL 0)
                message(WARNING "  minimp3_ex.h 下载失败, 请手动下载")
            endif()
        endif()

        # dr_flac (FLAC解码, Public Domain)
        if(NOT EXISTS "${DEPS_DIR}/dr_flac.h")
            message(STATUS "  下载 dr_flac.h ...")
            file(DOWNLOAD
                "https://raw.githubusercontent.com/mackron/dr_libs/master/dr_flac.h"
                "${DEPS_DIR}/dr_flac.h"
                STATUS download_status
                SHOW_PROGRESS
            )
            list(GET download_status 0 status_code)
            if(NOT status_code EQUAL 0)
                message(WARNING "  dr_flac.h 下载失败, 请手动下载")
            endif()
        endif()

        # dr_wav (WAV读写, Public Domain)
        if(NOT EXISTS "${DEPS_DIR}/dr_wav.h")
            message(STATUS "  下载 dr_wav.h ...")
            file(DOWNLOAD
                "https://raw.githubusercontent.com/mackron/dr_libs/master/dr_wav.h"
                "${DEPS_DIR}/dr_wav.h"
                STATUS download_status
                SHOW_PROGRESS
            )
            list(GET download_status 0 status_code)
            if(NOT status_code EQUAL 0)
                message(WARNING "  dr_wav.h 下载失败, 请手动下载")
            endif()
        endif()

        message(STATUS "第三方库下载完成")
    endif()

    # ---- 验证第三方库是否存在 ----
    set(DEPS_DIR "${CMAKE_CURRENT_SOURCE_DIR}/include/third_party")
    set(MISSING_DEPS "")

    if(NOT EXISTS "${DEPS_DIR}/minimp3_ex.h")
        list(APPEND MISSING_DEPS "minimp3_ex.h (MP3解码)")
    endif()
    if(NOT EXISTS "${DEPS_DIR}/dr_flac.h")
        list(APPEND MISSING_DEPS "dr_flac.h (FLAC解码)")
    endif()
    if(NOT EXISTS "${DEPS_DIR}/dr_wav.h")
        list(APPEND MISSING_DEPS "dr_wav.h (WAV读写)")
    endif()

    if(MISSING_DEPS)
        message(WARNING "")
        message(WARNING "!!! 缺少以下必需的第三方音频库文件 !!!")
        foreach(dep ${MISSING_DEPS})
            message(WARNING "    - ${dep}")
        endforeach()
        message(WARNING "")
        message(WARNING "解决方案:")
        message(WARNING "  1. 手动下载到 ${DEPS_DIR}/ 目录:")
        message(WARNING "     - minimp3_ex.h: https://github.com/lieff/minimp3")
        message(WARNING "     - dr_flac.h:      https://github.com/mackron/dr_libs")
        message(WARNING "     - dr_wav.h:       https://github.com/mackron/dr_libs")
        message(WARNING "")
        message(WARNING "  2. 或使用 CMake 选项自动下载:")
        message(WARNING "     cmake -DAUDIOCORE_DOWNLOAD_DEPS=ON ..")
        message(WARNING "")
        message(FATAL_ERROR "缺少必需的第三方库, 构建终止")
    else()
        message(STATUS "所有第三方库已就绪")
    endif()
else()
    message(STATUS "AudioCore 已禁用, 使用原有音频引擎")
endif()


# ================================================================
#                     源文件和头文件配置
# ================================================================

# 核心源文件
set(SOURCES
    src/core/audio_engine.cpp
    src/core/audio_decoder.cpp
    src/core/audio_processor.cpp
    src/core/media_scanner.cpp
    src/core/library_manager.cpp
    src/core/decoder_factory.cpp
    src/utils/logger.cpp
    src/utils/file_utils.cpp
)

# AudioCore 源文件 (如果启用)
if(USE_AUDIOCORE)
    list(APPEND SOURCES 
        ${AUDIOCORE_SOURCES}
        src/core/native_decoder.cpp
    )
endif()

# FFmpeg decoder source (if enabled)
if(USE_FFMPEG)
    list(APPEND SOURCES src/core/ffmpeg_decoder.cpp)
endif()

# 头文件
set(HEADERS
    include/core/audio_engine.h
    include/core/audio_decoder.h
    include/core/audio_processor.h
    include/core/media_scanner.h
    include/core/library_manager.h
    include/core/i_audio_decoder.h
    include/utils/logger.h
    include/utils/file_utils.h
    include/archoera_core.h
)

if(USE_AUDIOCORE)
    list(APPEND HEADERS ${AUDIOCORE_HEADERS})
endif()


# ================================================================
#                      创建库目标 (必须先于 target_* 命令)
# ================================================================
add_library(${PROJECT_NAME} ${SOURCES} ${HEADERS})


# ================================================================
#               目标属性设置 (在 add_library 之后)
# ================================================================

# AudioCore 编译定义
if(USE_AUDIOCORE)
    target_compile_definitions(${PROJECT_NAME} PUBLIC USE_AUDIOCORE)
endif()

# 包含目录
target_include_directories(${PROJECT_NAME}
    PUBLIC
        $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
        $<INSTALL_INTERFACE:include>
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}/src
)

# 编译选项
if(MSVC)
    target_compile_options(${PROJECT_NAME} PRIVATE /W4 /WX-)
else()
    target_compile_options(${PROJECT_NAME} PRIVATE -Wall -Wextra)
endif()


# ================================================================ 
#              FFmpeg Fallback Decoder Backend
# ================================================================
if(USE_FFMPEG)
    message(STATUS "============================================")
    message(STATUS "  Enabling FFmpeg fallback decoder backend")
    message(STATUS "============================================")

    # Priority: 1. Manual paths, 2. FFMPEG_ROOT, 3. Project-local, 4. pkg-config
    
    set(FFMPEG_FOUND FALSE)
    set(FFMPEG_LIBS "")
    set(FFMPEG_INCLUDE_DIRS "")
    
    # 1. Check manually specified paths
    if(FFMPEG_LIBRARY_DIR AND FFMPEG_INCLUDE_DIR)
        message(STATUS "Using manually specified FFmpeg paths:")
        message(STATUS "  Library: ${FFMPEG_LIBRARY_DIR}")
        message(STATUS "  Include: ${FFMPEG_INCLUDE_DIR}")
        
        foreach(LIB_NAME avcodec avformat avutil swresample)
            find_library(${LIB_NAME}_LIB
                NAMES ${LIB_NAME} ${LIB_NAME}-61 ${LIB_NAME}-60 lib${LIB_NAME}
                PATHS ${FFMPEG_LIBRARY_DIR}
                NO_DEFAULT_PATH
            )
            if(${LIB_NAME}_LIB)
                list(APPEND FFMPEG_LIBS ${${LIB_NAME}_LIB})
                message(STATUS "  Found ${LIB_NAME}: ${${LIB_NAME}_LIB}")
            endif()
        endforeach()
        
        if(FFMPEG_LIBS)
            set(FFMPEG_INCLUDE_DIRS ${FFMPEG_INCLUDE_DIR})
            set(FFMPEG_FOUND TRUE)
        endif()
    endif()
    
    # 2. Check FFMPEG_ROOT
    if(NOT FFMPEG_FOUND AND FFMPEG_ROOT)
        message(STATUS "Checking FFMPEG_ROOT: ${FFMPEG_ROOT}")
        
        set(FFMPEG_LIB_DIR "${FFMPEG_ROOT}/lib")
        set(FFMPEG_INC_DIR "${FFMPEG_ROOT}/include")
        
        if(EXISTS "${FFMPEG_LIB_DIR}" AND EXISTS "${FFMPEG_INC_DIR}")
            foreach(LIB_NAME avcodec avformat avutil swresample)
                find_library(${LIB_NAME}_LIB
                    NAMES ${LIB_NAME} ${LIB_NAME}-61 ${LIB_NAME}-60 lib${LIB_NAME}
                    PATHS ${FFMPEG_LIB_DIR}
                    NO_DEFAULT_PATH
                )
                if(${LIB_NAME}_LIB)
                    list(APPEND FFMPEG_LIBS ${${LIB_NAME}_LIB})
                endif()
            endforeach()
            
            if(FFMPEG_LIBS)
                set(FFMPEG_INCLUDE_DIRS ${FFMPEG_INC_DIR})
                set(FFMPEG_FOUND TRUE)
                message(STATUS "Found FFmpeg in FFMPEG_ROOT")
            endif()
        endif()
    endif()
    
    # 3. Check project-local ffmpeg-win directory
    if(NOT FFMPEG_FOUND)
        set(PROJECT_FFMPEG "${CMAKE_CURRENT_SOURCE_DIR}/../ffmpeg-win")
        if(EXISTS "${PROJECT_FFMPEG}")
            message(STATUS "Checking project-local FFmpeg: ${PROJECT_FFMPEG}")
            
            set(FFMPEG_LIB_DIR "${PROJECT_FFMPEG}/lib")
            set(FFMPEG_INC_DIR "${PROJECT_FFMPEG}/include")
            
            if(EXISTS "${FFMPEG_LIB_DIR}" AND EXISTS "${FFMPEG_INC_DIR}")
                foreach(LIB_NAME avcodec avformat avutil swresample)
                    find_library(${LIB_NAME}_LIB
                        NAMES ${LIB_NAME} ${LIB_NAME}-61 ${LIB_NAME}-60 lib${LIB_NAME}
                        PATHS ${FFMPEG_LIB_DIR}
                        NO_DEFAULT_PATH
                    )
                    if(${LIB_NAME}_LIB)
                        list(APPEND FFMPEG_LIBS ${${LIB_NAME}_LIB})
                    endif()
                endforeach()
                
                if(FFMPEG_LIBS)
                    set(FFMPEG_INCLUDE_DIRS ${FFMPEG_INC_DIR})
                    set(FFMPEG_FOUND TRUE)
                    message(STATUS "Found FFmpeg in project-local directory")
                endif()
            endif()
        endif()
    endif()
    
    # 4. Use pkg-config as fallback
    if(NOT FFMPEG_FOUND)
        find_package(PkgConfig QUIET)
        if(PkgConfig_FOUND)
            pkg_check_modules(FFMPEG_PKG
                libavformat>=58.0
                libavcodec>=58.0
                libavutil>=56.0
                libswresample>=3.0
                QUIET
            )
            
            if(FFMPEG_PKG_FOUND)
                set(FFMPEG_LIBS ${FFMPEG_PKG_LIBRARIES})
                set(FFMPEG_INCLUDE_DIRS ${FFMPEG_PKG_INCLUDE_DIRS})
                set(FFMPEG_FOUND TRUE)
                message(STATUS "Found FFmpeg via pkg-config")
            endif()
        endif()
    endif()
    
    # Configure FFmpeg linking
    if(FFMPEG_FOUND)
        message(STATUS "FFmpeg configured successfully")
        message(STATUS "  Libraries: ${FFMPEG_LIBS}")
        message(STATUS "  Include: ${FFMPEG_INCLUDE_DIRS}")
        
        target_compile_definitions(${PROJECT_NAME} PUBLIC USE_FFMPEG_FALLBACK)
        target_include_directories(${PROJECT_NAME} PRIVATE ${FFMPEG_INCLUDE_DIRS})
        
        if(FFMPEG_STATIC)
            # Static linking (GPL-3 allows this)
            message(STATUS "  Linking: STATIC (GPL-3 compliant)")
            target_link_libraries(${PROJECT_NAME} PRIVATE ${FFMPEG_LIBS})
            
            if(WIN32)
                target_link_libraries(${PROJECT_NAME} PRIVATE ws2_32 secur32 bcrypt)
            endif()
            if(UNIX AND NOT APPLE)
                target_link_libraries(${PROJECT_NAME} PRIVATE pthread dl m)
            endif()
        else()
            # Dynamic linking
            message(STATUS "  Linking: DYNAMIC")
            target_link_libraries(${PROJECT_NAME} PRIVATE ${FFMPEG_LIBS})
            
            # Set rpath for portable deployment
            if(APPLE)
                set_target_properties(${PROJECT_NAME} PROPERTIES
                    INSTALL_RPATH "@loader_path/../ffmpeg-win/lib"
                )
            elseif(UNIX)
                set_target_properties(${PROJECT_NAME} PROPERTIES
                    INSTALL_RPATH "$ORIGIN/../ffmpeg-win/lib"
                )
            endif()
        endif()
    else()
        message(WARNING "FFmpeg not found, fallback decoder disabled")
        if(FFMPEG_REQUIRED)
            message(FATAL_ERROR "FFmpeg required but not found")
        endif()
    endif()
else()
    message(STATUS "FFmpeg disabled, using AudioCore native decoders only")
endif()


# ================================================================
#                   Windows 平台特定配置 (WASAPI)
# ================================================================
if(WIN32)
    set(CMAKE_WINDOWS_EXPORT_ALL_SYMBOLS ON)
    target_compile_definitions(${PROJECT_NAME} PRIVATE
        _CRT_SECURE_NO_WARNINGS
        NOMINMAX
        WIN32_LEAN_AND_MEAN
        COBJMACROS
    )
    target_link_libraries(${PROJECT_NAME} PRIVATE ole32)
endif()

# ================================================================
#                   macOS CoreAudio 配置
# ================================================================
if(APPLE)
    find_library(COREAUDIO_LIBRARY AudioToolbox REQUIRED)
    find_library(COREFOUNDATION_LIBRARY CoreFoundation REQUIRED)
    target_link_libraries(${PROJECT_NAME} PRIVATE
        ${COREAUDIO_LIBRARY}
        ${COREFOUNDATION_LIBRARY}
    )
endif()

# ================================================================
#                   Linux ALSA/PulseAudio 配置
# ================================================================
if(UNIX AND NOT APPLE)
    pkg_check_modules(ALSA alsa>=1.1 QUIET)
    if(ALSA_FOUND)
        target_include_directories(${PROJECT_NAME} PRIVATE ${ALSA_INCLUDE_DIRS})
        target_link_libraries(${PROJECT_NAME} PRIVATE ${ALSA_LIBRARIES})
        message(STATUS "找到 ALSA: ${ALSA_VERSION}")
    else()
        message(WARNING "未找到ALSA, Linux音频降级模式可能不可用")
    endif()
    target_link_libraries(${PROJECT_NAME} PRIVATE pthread dl)
endif()


# ================================================================
#                      安装规则
# ================================================================
install(TARGETS ${PROJECT_NAME}
    EXPORT ${PROJECT_NAME}-targets
    LIBRARY DESTINATION lib
    ARCHIVE DESTINATION lib
    RUNTIME DESTINATION bin
    INCLUDES DESTINATION include
)

install(DIRECTORY include/ DESTINATION include)

install(EXPORT ${PROJECT_NAME}-targets
    FILE ${PROJECT_NAME}-targets.cmake
    NAMESPACE ${PROJECT_NAME}::
    DESTINATION lib/cmake/${PROJECT_NAME}
)

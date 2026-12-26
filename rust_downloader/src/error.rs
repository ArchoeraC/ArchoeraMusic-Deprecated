use thiserror::Error;

#[derive(Error, Debug)]
pub enum DownloadError {
    #[error("Network error: {0}")]
    NetworkError(String),

    #[error("HTTP error: {0}")]
    HttpError(u16),

    #[error("I/O error: {0}")]
    IoError(String),

    #[error("Channel error: {0}")]
    ChannelError(String),

    #[error("Invalid URL: {0}")]
    InvalidUrl(String),

    #[error("Download cancelled: {0}")]
    Cancelled(String),

    #[error("Storage error: {0}")]
    StorageError(String),

    #[error("Task not found: {0}")]
    TaskNotFound(String),

    #[error("Duplicate task: {0}")]
    DuplicateTask(String),
}

pub type Result<T> = std::result::Result<T, DownloadError>;

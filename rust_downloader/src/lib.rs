use std::path::PathBuf;

pub mod downloader;
pub mod error;
pub mod manager;
pub mod models;

pub use downloader::{DownloadTask, Downloader};
pub use error::{DownloadError, Result};
pub use manager::DownloadManager;
pub use models::{DownloadInfo, DownloadProgress, DownloadStatus, Quality};

/// Initialize the downloader
pub fn init() -> Result<()> {
    env_logger::Builder::from_env(env_logger::Env::default().default_filter_or("info"))
        .init();
    log::info!("Archoera Downloader initialized");
    Ok(())
}

/// Create a new download manager
pub fn create_manager(save_dir: PathBuf) -> DownloadManager {
    DownloadManager::new(save_dir)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_init() {
        assert!(init().is_ok());
    }
}
